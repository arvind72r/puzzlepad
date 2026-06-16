import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The sound effects the app can play.
enum Sfx { tap, merge, match, error, coin, star, win }

const Map<Sfx, String> _assets = {
  Sfx.tap: 'sounds/tap.wav',
  Sfx.merge: 'sounds/merge.wav',
  Sfx.match: 'sounds/match.wav',
  Sfx.error: 'sounds/error.wav',
  Sfx.coin: 'sounds/coin.wav',
  Sfx.star: 'sounds/star.wav',
  Sfx.win: 'sounds/win.wav',
};

/// Centralised, low-latency sound + haptics. A small pool of players lets
/// rapid effects (e.g. fast 2048 swipes) overlap without cutting each other.
class SoundService extends ChangeNotifier {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const _kSound = 'pp_sound_on';
  static const _kHaptics = 'pp_haptics_on';
  static const _poolSize = 4;

  final List<AudioPlayer> _pool = [];
  int _next = 0;
  bool _ready = false;

  bool _soundOn = true;
  bool _hapticsOn = true;

  bool get soundOn => _soundOn;
  bool get hapticsOn => _hapticsOn;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _soundOn = prefs.getBool(_kSound) ?? true;
    _hapticsOn = prefs.getBool(_kHaptics) ?? true;
    for (var i = 0; i < _poolSize; i++) {
      final p = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await p.setPlayerMode(PlayerMode.lowLatency);
      _pool.add(p);
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> setSound(bool on) async {
    _soundOn = on;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSound, on);
    notifyListeners();
  }

  Future<void> setHaptics(bool on) async {
    _hapticsOn = on;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kHaptics, on);
    notifyListeners();
  }

  /// Play a sound effect and optionally fire a matching haptic.
  void play(Sfx sfx, {HapticKind? haptic}) {
    if (haptic != null) _haptic(haptic);
    if (!_soundOn || !_ready) return;
    final player = _pool[_next];
    _next = (_next + 1) % _pool.length;
    // Fire-and-forget; errors (e.g. asset missing on web) shouldn't crash play.
    player.play(AssetSource(_assets[sfx]!), volume: 1.0).catchError((_) {});
  }

  void _haptic(HapticKind kind) {
    if (!_hapticsOn) return;
    switch (kind) {
      case HapticKind.selection:
        HapticFeedback.selectionClick();
      case HapticKind.light:
        HapticFeedback.lightImpact();
      case HapticKind.medium:
        HapticFeedback.mediumImpact();
      case HapticKind.heavy:
        HapticFeedback.heavyImpact();
    }
  }

  // ---- convenience helpers used across the games --------------------------

  void tap() => play(Sfx.tap, haptic: HapticKind.selection);
  void merge() => play(Sfx.merge, haptic: HapticKind.light);
  void match() => play(Sfx.match, haptic: HapticKind.medium);
  void error() => play(Sfx.error, haptic: HapticKind.heavy);
  void coin() => play(Sfx.coin, haptic: HapticKind.light);
  void win() => play(Sfx.win, haptic: HapticKind.heavy);

  @override
  void dispose() {
    for (final p in _pool) {
      p.dispose();
    }
    super.dispose();
  }
}

enum HapticKind { selection, light, medium, heavy }
