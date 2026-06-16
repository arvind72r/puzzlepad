import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/achievement.dart';
import '../models/game_meta.dart';

/// Result of recording a finished level — used to drive the win dialog.
class LevelOutcome {
  final int stars;
  final int coinsAwarded;
  final bool isNewBest;
  final List<Achievement> newAchievements;

  const LevelOutcome({
    required this.stars,
    required this.coinsAwarded,
    required this.isNewBest,
    required this.newAchievements,
  });
}

/// Global, persisted player profile: coins, per-level stars and achievements.
///
/// Everything is stored as a single JSON blob in [SharedPreferences] so a save
/// is one cheap write.
class PlayerStore extends ChangeNotifier {
  static const _key = 'puzzlepad_profile_v1';

  int _coins = 0;
  // gameId -> (levelIndex -> stars 0..3)
  final Map<String, Map<int, int>> _stars = {};
  // gameId -> best score (higher is better)
  final Map<String, int> _bestScores = {};
  final Set<String> _unlocked = {};

  bool _loaded = false;

  int get coins => _coins;
  bool get isLoaded => _loaded;

  int get totalStars =>
      _stars.values.fold(0, (sum, m) => sum + m.values.fold(0, (s, v) => s + v));

  Set<String> get unlockedAchievements => Set.unmodifiable(_unlocked);

  int starsFor(String gameId, int level) => _stars[gameId]?[level] ?? 0;

  int bestScore(String gameId) => _bestScores[gameId] ?? 0;

  /// Stars earned within a single game.
  int gameStars(String gameId) =>
      (_stars[gameId]?.values ?? const <int>[]).fold(0, (s, v) => s + v);

  /// Max stars achievable in a game (3 per level).
  int gameMaxStars(String gameId) => Games.byId(gameId).levelCount * 3;

  /// Level 0 is always open; later levels need ≥1 star on the previous one.
  bool isLevelUnlocked(String gameId, int level) {
    if (level <= 0) return true;
    return starsFor(gameId, level - 1) >= 1;
  }

  /// Highest level the player can currently play in a game.
  int currentLevel(String gameId) {
    final count = Games.byId(gameId).levelCount;
    for (var i = 0; i < count; i++) {
      if (starsFor(gameId, i) == 0) return i;
    }
    return count - 1;
  }

  // ---- persistence ---------------------------------------------------------

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _coins = (data['coins'] as num?)?.toInt() ?? 0;
        final stars = data['stars'] as Map<String, dynamic>? ?? {};
        stars.forEach((game, levels) {
          final m = <int, int>{};
          (levels as Map<String, dynamic>).forEach((lvl, v) {
            m[int.parse(lvl)] = (v as num).toInt();
          });
          _stars[game] = m;
        });
        final best = data['best'] as Map<String, dynamic>? ?? {};
        best.forEach((game, v) => _bestScores[game] = (v as num).toInt());
        _unlocked.addAll((data['unlocked'] as List?)?.cast<String>() ?? const []);
      } catch (_) {
        // Corrupt save — start fresh rather than crash.
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final data = {
      'coins': _coins,
      'stars': _stars.map(
        (game, levels) =>
            MapEntry(game, levels.map((k, v) => MapEntry(k.toString(), v))),
      ),
      'best': _bestScores,
      'unlocked': _unlocked.toList(),
    };
    await prefs.setString(_key, jsonEncode(data));
  }

  // ---- mutations -----------------------------------------------------------

  void addCoins(int amount) {
    if (amount == 0) return;
    _coins += amount;
    _checkAchievements();
    _save();
    notifyListeners();
  }

  /// Spend coins if affordable. Returns true on success.
  bool spendCoins(int amount) {
    if (_coins < amount) return false;
    _coins -= amount;
    _save();
    notifyListeners();
    return true;
  }

  /// Record a completed level.
  ///
  /// [baseReward] is the coins the game thinks the run was worth. Full reward
  /// is granted only when the player beats their previous star count, so a
  /// perfected level can't be farmed (a small replay token is given instead).
  LevelOutcome recordLevel(
    String gameId,
    int level,
    int stars, {
    int score = 0,
    int baseReward = 30,
  }) {
    stars = stars.clamp(0, 3);
    final prev = starsFor(gameId, level);
    final improved = stars > prev;

    if (improved) {
      (_stars[gameId] ??= {})[level] = stars;
    }

    var isNewBest = false;
    if (score > bestScore(gameId)) {
      _bestScores[gameId] = score;
      isNewBest = true;
    }

    final awarded = improved ? baseReward + stars * 10 : 5;
    _coins += awarded;

    final newAchievements = _checkAchievements();
    _save();
    notifyListeners();

    return LevelOutcome(
      stars: stars,
      coinsAwarded: awarded,
      isNewBest: isNewBest,
      newAchievements: newAchievements,
    );
  }

  /// Evaluate every achievement; unlock & reward any newly satisfied ones.
  List<Achievement> _checkAchievements() {
    final newly = <Achievement>[];
    for (final a in Achievements.all) {
      if (_unlocked.contains(a.id)) continue;
      if (_satisfied(a.id)) {
        _unlocked.add(a.id);
        _coins += a.coinReward;
        newly.add(a);
      }
    }
    // Newly unlocked achievements can push coins/stars high enough to unlock
    // further ones — re-check once.
    if (newly.isNotEmpty) {
      for (final a in Achievements.all) {
        if (_unlocked.contains(a.id)) continue;
        if (_satisfied(a.id)) {
          _unlocked.add(a.id);
          _coins += a.coinReward;
          newly.add(a);
        }
      }
    }
    return newly;
  }

  bool _satisfied(String id) {
    switch (id) {
      case 'first_win':
        return totalStars >= 1;
      case 'three_star':
        return _stars.values.any((m) => m.values.any((s) => s >= 3));
      case 'star_collector':
        return totalStars >= 25;
      case 'rich':
        return _coins >= 500;
      case 'master_2048':
        return _gameComplete(Games.game2048);
      case 'master_memory':
        return _gameComplete(Games.memory);
      case 'master_sudoku':
        return _gameComplete(Games.sudoku);
      case 'completionist':
        return Games.all.every((g) => gameStars(g.id) == gameMaxStars(g.id));
      default:
        return false;
    }
  }

  bool _gameComplete(String gameId) {
    final count = Games.byId(gameId).levelCount;
    for (var i = 0; i < count; i++) {
      if (starsFor(gameId, i) == 0) return false;
    }
    return true;
  }

  /// Wipe all progress (used by the settings reset).
  Future<void> reset() async {
    _coins = 0;
    _stars.clear();
    _bestScores.clear();
    _unlocked.clear();
    await _save();
    notifyListeners();
  }
}
