import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/game_meta.dart';
import '../services/player_store.dart';
import '../services/sound_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/level_complete_dialog.dart';

/// Per-level configuration for 2048.
class _Level2048 {
  final int size;
  final int target;
  const _Level2048(this.size, this.target);
}

const List<_Level2048> _levels = [
  _Level2048(4, 64),
  _Level2048(4, 128),
  _Level2048(4, 256),
  _Level2048(4, 512),
  _Level2048(4, 1024),
  _Level2048(4, 2048),
  _Level2048(5, 2048),
  _Level2048(3, 512),
];

enum _Dir { left, right, up, down }

class Game2048Screen extends StatefulWidget {
  final int level;
  const Game2048Screen({super.key, required this.level});

  @override
  State<Game2048Screen> createState() => _Game2048ScreenState();
}

class _Game2048ScreenState extends State<Game2048Screen> {
  static const int _undoCost = 15;

  late int _n;
  late int _target;
  late List<int> _cells;
  int _score = 0;
  int _maxTile = 0;
  bool _won = false;
  bool _claimed = false;
  final _rng = Random();

  // Snapshot for a single undo.
  List<int>? _prevCells;
  int _prevScore = 0;

  _Level2048 get _cfg => _levels[widget.level % _levels.length];

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    final cfg = _cfg;
    _n = cfg.size;
    _target = cfg.target;
    _cells = List.filled(_n * _n, 0);
    _score = 0;
    _maxTile = 0;
    _won = false;
    _claimed = false;
    _prevCells = null;
    _spawn();
    _spawn();
    setState(() {});
  }

  void _spawn() {
    final empty = <int>[];
    for (var i = 0; i < _cells.length; i++) {
      if (_cells[i] == 0) empty.add(i);
    }
    if (empty.isEmpty) return;
    final idx = empty[_rng.nextInt(empty.length)];
    _cells[idx] = _rng.nextDouble() < 0.9 ? 2 : 4;
  }

  // Slide & merge one line to the "start"; returns new line + score gained.
  (List<int>, int) _slide(List<int> line) {
    final nums = line.where((x) => x != 0).toList();
    final out = <int>[];
    var gained = 0;
    for (var i = 0; i < nums.length; i++) {
      if (i + 1 < nums.length && nums[i] == nums[i + 1]) {
        final merged = nums[i] * 2;
        out.add(merged);
        gained += merged;
        i++;
      } else {
        out.add(nums[i]);
      }
    }
    while (out.length < line.length) {
      out.add(0);
    }
    return (out, gained);
  }

  List<int> _line(int index, _Dir dir) {
    final line = <int>[];
    for (var i = 0; i < _n; i++) {
      switch (dir) {
        case _Dir.left:
          line.add(_cells[index * _n + i]);
        case _Dir.right:
          line.add(_cells[index * _n + (_n - 1 - i)]);
        case _Dir.up:
          line.add(_cells[i * _n + index]);
        case _Dir.down:
          line.add(_cells[(_n - 1 - i) * _n + index]);
      }
    }
    return line;
  }

  void _setLine(int index, _Dir dir, List<int> line) {
    for (var i = 0; i < _n; i++) {
      switch (dir) {
        case _Dir.left:
          _cells[index * _n + i] = line[i];
        case _Dir.right:
          _cells[index * _n + (_n - 1 - i)] = line[i];
        case _Dir.up:
          _cells[i * _n + index] = line[i];
        case _Dir.down:
          _cells[(_n - 1 - i) * _n + index] = line[i];
      }
    }
  }

  void _move(_Dir dir) {
    if (_claimed) return;
    final before = List<int>.from(_cells);
    final beforeScore = _score;
    var moved = false;
    var gained = 0;

    for (var i = 0; i < _n; i++) {
      final (newLine, g) = _slide(_line(i, dir));
      final old = _line(i, dir);
      if (!_listEq(old, newLine)) moved = true;
      gained += g;
      _setLine(i, dir, newLine);
    }

    if (!moved) {
      setState(() {});
      return;
    }

    SoundService.instance.play(
      gained > 0 ? Sfx.merge : Sfx.tap,
      haptic: gained > 0 ? HapticKind.light : HapticKind.selection,
    );

    _prevCells = before;
    _prevScore = beforeScore;
    _score += gained;
    _spawn();
    _maxTile = _cells.reduce(max);

    if (!_won && _maxTile >= _target) {
      _won = true;
    }

    setState(() {});

    if (!_canMove()) {
      _finish(reachedTarget: _maxTile >= _target);
    }
  }

  bool _canMove() {
    if (_cells.contains(0)) return true;
    for (var r = 0; r < _n; r++) {
      for (var c = 0; c < _n; c++) {
        final v = _cells[r * _n + c];
        if (c + 1 < _n && _cells[r * _n + c + 1] == v) return true;
        if (r + 1 < _n && _cells[(r + 1) * _n + c] == v) return true;
      }
    }
    return false;
  }

  bool _listEq(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _undo() {
    if (_prevCells == null || _claimed) return;
    final store = context.read<PlayerStore>();
    if (!store.spendCoins(_undoCost)) {
      _toast('Need $_undoCost coins to undo');
      return;
    }
    setState(() {
      _cells = _prevCells!;
      _score = _prevScore;
      _maxTile = _cells.reduce(max);
      _prevCells = null;
    });
  }

  int _stars() {
    if (_maxTile >= _target * 4) return 3;
    if (_maxTile >= _target * 2) return 2;
    if (_maxTile >= _target) return 1;
    return 0;
  }

  Future<void> _finish({required bool reachedTarget}) async {
    if (_claimed) return;
    _claimed = true;
    SoundService.instance.play(reachedTarget ? Sfx.win : Sfx.error,
        haptic: reachedTarget ? HapticKind.heavy : HapticKind.medium);
    final stars = _stars();
    final store = context.read<PlayerStore>();
    final outcome = store.recordLevel(
      Games.game2048,
      widget.level,
      stars,
      score: _score,
      baseReward: 30,
    );
    if (!mounted) return;
    final action = await showLevelCompleteDialog(
      context,
      won: reachedTarget,
      outcome: outcome,
      hasNext: widget.level + 1 < _levels.length,
      subtitle: reachedTarget
          ? 'Best tile: $_maxTile • Score $_score'
          : 'You reached $_maxTile. Target was $_target.',
    );
    if (!mounted) return;
    switch (action) {
      case LevelDialogAction.replay:
        _start();
      case LevelDialogAction.next:
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => Game2048Screen(level: widget.level + 1),
          ),
        );
      case LevelDialogAction.home:
      case null:
        if (mounted) Navigator.pop(context);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlayerStore>();
    return GradientScaffold(
      appBar: AppBar(
        title: Text('2048 · Level ${widget.level + 1}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: CoinPill(coins: store.coins)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                StatChip(
                  icon: Icons.flag_rounded,
                  label: 'Target',
                  value: '$_target',
                  color: AppColors.accent,
                ),
                StatChip(
                  icon: Icons.bolt_rounded,
                  label: 'Score',
                  value: '$_score',
                ),
                StatChip(
                  icon: Icons.trending_up_rounded,
                  label: 'Best tile',
                  value: '$_maxTile',
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GestureDetector(
                    onPanEnd: (d) {
                      final v = d.velocity.pixelsPerSecond;
                      if (v.dx.abs() > v.dy.abs()) {
                        _move(v.dx > 0 ? _Dir.right : _Dir.left);
                      } else {
                        _move(v.dy > 0 ? _Dir.down : _Dir.up);
                      }
                    },
                    child: _buildBoard(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _prevCells == null ? null : _undo,
                    icon: const Icon(Icons.undo_rounded),
                    label: const Text('Undo (15)'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: BorderSide(
                          color: AppColors.textMuted.withValues(alpha: .4)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _won
                      ? ElevatedButton.icon(
                          onPressed: () => _finish(reachedTarget: true),
                          icon: const Icon(Icons.emoji_events_rounded),
                          label: const Text('Claim'),
                        )
                      : OutlinedButton.icon(
                          onPressed: _start,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Restart'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            side: BorderSide(
                                color:
                                    AppColors.textMuted.withValues(alpha: .4)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBoard() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _n,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: _cells.length,
        itemBuilder: (context, i) => _Tile(value: _cells[i]),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final int value;
  const _Tile({required this.value});

  static const Map<int, Color> _palette = {
    0: Color(0xFF2E3145),
    2: Color(0xFF8E7CFF),
    4: Color(0xFF6C5CE7),
    8: Color(0xFFFF9F43),
    16: Color(0xFFFF7F50),
    32: Color(0xFFFF6B6B),
    64: Color(0xFFEE5253),
    128: Color(0xFFFECA57),
    256: Color(0xFFF6C90E),
    512: Color(0xFF1DD1A1),
    1024: Color(0xFF10AC84),
    2048: Color(0xFF00D2D3),
    4096: Color(0xFF5F27CD),
  };

  @override
  Widget build(BuildContext context) {
    final color = _palette[value] ?? const Color(0xFF341F97);
    final fontSize = value >= 1024
        ? 20.0
        : value >= 128
            ? 26.0
            : 30.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: value == 0
          ? null
          : FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Text(
                  '$value',
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w900,
                    color: value <= 4 ? Colors.white : const Color(0xFF1A1A2E),
                  ),
                ),
              ),
            ),
    );
  }
}
