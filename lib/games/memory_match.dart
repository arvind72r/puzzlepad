import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/game_meta.dart';
import '../services/player_store.dart';
import '../services/sound_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/level_complete_dialog.dart';

/// (columns, rows) per level. Product is always even.
const List<List<int>> _layouts = [
  [2, 2],
  [3, 2],
  [4, 3],
  [4, 4],
  [5, 4],
  [6, 4],
  [6, 5],
  [6, 6],
];

const List<String> _emojis = [
  '🍎', '🚀', '🌟', '🐶', '🍕', '🎈', '🦄', '🎸',
  '🍩', '🐬', '🌈', '⚽', '🎁', '🦋', '🍔', '👾',
  '🐢', '🍉',
];

class MemoryMatchScreen extends StatefulWidget {
  final int level;
  const MemoryMatchScreen({super.key, required this.level});

  @override
  State<MemoryMatchScreen> createState() => _MemoryMatchScreenState();
}

class _MemoryMatchScreenState extends State<MemoryMatchScreen> {
  late int _cols;
  late int _rows;
  late int _pairs;
  late List<int> _cards; // pair id per position
  final Set<int> _matched = {};
  final List<int> _flipped = [];
  int _moves = 0;
  bool _busy = false;
  bool _done = false;

  Timer? _timer;
  int _seconds = 0;

  List<int> get _layout => _layouts[widget.level % _layouts.length];

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _cols = _layout[0];
    _rows = _layout[1];
    _pairs = (_cols * _rows) ~/ 2;
    final ids = <int>[];
    for (var i = 0; i < _pairs; i++) {
      ids..add(i)..add(i);
    }
    ids.shuffle(Random());
    setState(() {
      _cards = ids;
      _matched.clear();
      _flipped.clear();
      _moves = 0;
      _busy = false;
      _done = false;
      _seconds = 0;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_done) setState(() => _seconds++);
    });
  }

  void _onTap(int index) {
    if (_busy || _done) return;
    if (_matched.contains(index) || _flipped.contains(index)) return;

    SoundService.instance.tap();
    setState(() => _flipped.add(index));

    if (_flipped.length == 2) {
      _moves++;
      final a = _flipped[0];
      final b = _flipped[1];
      if (_cards[a] == _cards[b]) {
        SoundService.instance.match();
        setState(() {
          _matched..add(a)..add(b);
          _flipped.clear();
        });
        if (_matched.length == _cards.length) _finish();
      } else {
        SoundService.instance.error();
        _busy = true;
        Future.delayed(const Duration(milliseconds: 700), () {
          if (!mounted) return;
          setState(() {
            _flipped.clear();
            _busy = false;
          });
        });
      }
    }
  }

  int _stars() {
    if (_moves <= (_pairs * 1.4).ceil()) return 3;
    if (_moves <= _pairs * 2) return 2;
    return 1;
  }

  Future<void> _finish() async {
    _done = true;
    _timer?.cancel();
    SoundService.instance.win();
    final stars = _stars();
    final store = context.read<PlayerStore>();
    // Score rewards speed & efficiency.
    final score = max(0, _pairs * 100 - _moves * 5 - _seconds * 2);
    final outcome = store.recordLevel(
      Games.memory,
      widget.level,
      stars,
      score: score,
      baseReward: 25,
    );
    if (!mounted) return;
    final action = await showLevelCompleteDialog(
      context,
      won: true,
      outcome: outcome,
      hasNext: widget.level + 1 < _layouts.length,
      subtitle: '$_moves moves • ${_fmt(_seconds)}',
    );
    if (!mounted) return;
    switch (action) {
      case LevelDialogAction.replay:
        _start();
      case LevelDialogAction.next:
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => MemoryMatchScreen(level: widget.level + 1),
          ),
        );
      case LevelDialogAction.home:
      case null:
        if (mounted) Navigator.pop(context);
    }
  }

  String _fmt(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlayerStore>();
    return GradientScaffold(
      appBar: AppBar(
        title: Text('Memory · Level ${widget.level + 1}'),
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
                  icon: Icons.swap_horiz_rounded,
                  label: 'Moves',
                  value: '$_moves',
                ),
                StatChip(
                  icon: Icons.timer_outlined,
                  label: 'Time',
                  value: _fmt(_seconds),
                ),
                StatChip(
                  icon: Icons.check_circle_outline,
                  label: 'Pairs',
                  value: '${_matched.length ~/ 2}/$_pairs',
                  color: AppColors.success,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Center(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: _cols,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: _cards.length,
                      itemBuilder: (context, i) {
                        final faceUp =
                            _flipped.contains(i) || _matched.contains(i);
                        return _Card(
                          emoji: _emojis[_cards[i] % _emojis.length],
                          faceUp: faceUp,
                          matched: _matched.contains(i),
                          onTap: () => _onTap(i),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _start,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Restart'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side:
                      BorderSide(color: AppColors.textMuted.withValues(alpha: .4)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final String emoji;
  final bool faceUp;
  final bool matched;
  final VoidCallback onTap;

  const _Card({
    required this.emoji,
    required this.faceUp,
    required this.matched,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: anim,
          child: child,
        ),
        child: faceUp
            ? Container(
                key: const ValueKey('up'),
                decoration: BoxDecoration(
                  color: matched
                      ? AppColors.success.withValues(alpha: .25)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: matched ? AppColors.success : AppColors.primary,
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(emoji, style: const TextStyle(fontSize: 40)),
                  ),
                ),
              )
            : Container(
                key: const ValueKey('down'),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.question_mark_rounded,
                  color: Colors.white.withValues(alpha: .8),
                  size: 28,
                ),
              ),
      ),
    );
  }
}
