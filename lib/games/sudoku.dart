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

/// Number of given cells per level (lower = harder).
const List<int> _givensByLevel = [45, 42, 38, 35, 32, 30, 28, 26];
const int _maxMistakes = 5;
const int _hintCost = 20;

/// A generated puzzle: the solution and which cells start filled.
class SudokuPuzzle {
  final List<int> solution;
  final List<int> start;
  SudokuPuzzle(this.solution, this.start);
}

/// Backtracking generator + uniqueness-checking digger.
class SudokuEngine {
  final Random _rng;
  SudokuEngine([int? seed]) : _rng = Random(seed);

  SudokuPuzzle generate(int givens) {
    final solution = List<int>.filled(81, 0);
    _fill(solution);
    final puzzle = List<int>.from(solution);

    final cells = List<int>.generate(81, (i) => i)..shuffle(_rng);
    var remaining = 81;
    for (final c in cells) {
      if (remaining <= givens) break;
      final backup = puzzle[c];
      puzzle[c] = 0;
      // Keep removal only if the solution stays unique.
      if (_countSolutions(List<int>.from(puzzle), 2) != 1) {
        puzzle[c] = backup;
      } else {
        remaining--;
      }
    }
    return SudokuPuzzle(solution, puzzle);
  }

  bool _fill(List<int> g) {
    final idx = g.indexOf(0);
    if (idx == -1) return true;
    final candidates = List<int>.generate(9, (i) => i + 1)..shuffle(_rng);
    for (final v in candidates) {
      if (_ok(g, idx, v)) {
        g[idx] = v;
        if (_fill(g)) return true;
        g[idx] = 0;
      }
    }
    return false;
  }

  int _countSolutions(List<int> g, int limit) {
    final idx = g.indexOf(0);
    if (idx == -1) return 1;
    var count = 0;
    for (var v = 1; v <= 9; v++) {
      if (_ok(g, idx, v)) {
        g[idx] = v;
        count += _countSolutions(g, limit);
        g[idx] = 0;
        if (count >= limit) return count;
      }
    }
    return count;
  }

  bool _ok(List<int> g, int idx, int v) {
    final row = idx ~/ 9, col = idx % 9;
    for (var i = 0; i < 9; i++) {
      if (g[row * 9 + i] == v) return false;
      if (g[i * 9 + col] == v) return false;
    }
    final br = (row ~/ 3) * 3, bc = (col ~/ 3) * 3;
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        if (g[(br + r) * 9 + (bc + c)] == v) return false;
      }
    }
    return true;
  }
}

class SudokuScreen extends StatefulWidget {
  final int level;
  const SudokuScreen({super.key, required this.level});

  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

class _SudokuScreenState extends State<SudokuScreen> {
  late SudokuPuzzle _puzzle;
  late List<int> _cells;
  late List<bool> _fixed;
  late List<Set<int>> _notes;
  int? _selected;
  int _mistakes = 0;
  int _hintsUsed = 0;
  bool _noteMode = false;
  bool _done = false;
  bool _generating = true;

  Timer? _timer;
  int _seconds = 0;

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

  Future<void> _start() async {
    setState(() => _generating = true);
    _timer?.cancel();
    final givens = _givensByLevel[widget.level % _givensByLevel.length];
    // Generating (with uniqueness checks) can take a beat — keep UI responsive.
    final puzzle = await Future(() => SudokuEngine().generate(givens));
    if (!mounted) return;
    setState(() {
      _puzzle = puzzle;
      _cells = List<int>.from(puzzle.start);
      _fixed = puzzle.start.map((v) => v != 0).toList();
      _notes = List.generate(81, (_) => <int>{});
      _selected = null;
      _mistakes = 0;
      _hintsUsed = 0;
      _noteMode = false;
      _done = false;
      _seconds = 0;
      _generating = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_done) setState(() => _seconds++);
    });
  }

  void _selectCell(int idx) {
    if (_done) return;
    setState(() => _selected = idx);
  }

  void _input(int value) {
    final sel = _selected;
    if (sel == null || _done || _fixed[sel]) return;

    if (_noteMode) {
      setState(() {
        if (_notes[sel].contains(value)) {
          _notes[sel].remove(value);
        } else {
          _notes[sel].add(value);
        }
      });
      return;
    }

    setState(() {
      _notes[sel].clear();
      _cells[sel] = value;
    });

    if (value != _puzzle.solution[sel]) {
      SoundService.instance.error();
      _mistakes++;
      if (_mistakes >= _maxMistakes) {
        _finish(won: false);
        return;
      }
      setState(() {});
    } else {
      SoundService.instance.tap();
      // Clearing a value that was a conflict elsewhere — clean notes peers.
      _clearPeerNotes(sel, value);
      if (_isComplete()) _finish(won: true);
    }
  }

  void _erase() {
    final sel = _selected;
    if (sel == null || _done || _fixed[sel]) return;
    setState(() {
      _cells[sel] = 0;
      _notes[sel].clear();
    });
  }

  void _clearPeerNotes(int idx, int value) {
    final row = idx ~/ 9, col = idx % 9;
    for (var i = 0; i < 9; i++) {
      _notes[row * 9 + i].remove(value);
      _notes[i * 9 + col].remove(value);
    }
    final br = (row ~/ 3) * 3, bc = (col ~/ 3) * 3;
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        _notes[(br + r) * 9 + (bc + c)].remove(value);
      }
    }
  }

  void _hint() {
    if (_done) return;
    final store = context.read<PlayerStore>();
    // Prefer the selected empty cell, otherwise the first empty one.
    var target = _selected;
    if (target == null || _fixed[target] || _cells[target] == _puzzle.solution[target]) {
      target = null;
      for (var i = 0; i < 81; i++) {
        if (_cells[i] != _puzzle.solution[i]) {
          target = i;
          break;
        }
      }
    }
    if (target == null) return;
    if (!store.spendCoins(_hintCost)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Need $_hintCost coins for a hint'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }
    SoundService.instance.coin();
    _hintsUsed++;
    setState(() {
      _cells[target!] = _puzzle.solution[target];
      _notes[target].clear();
      _selected = target;
    });
    _clearPeerNotes(target, _puzzle.solution[target]);
    if (_isComplete()) _finish(won: true);
  }

  bool _isComplete() {
    for (var i = 0; i < 81; i++) {
      if (_cells[i] != _puzzle.solution[i]) return false;
    }
    return true;
  }

  int _stars() {
    if (_mistakes == 0 && _hintsUsed == 0) return 3;
    if (_mistakes <= 2 && _hintsUsed <= 1) return 2;
    return 1;
  }

  Future<void> _finish({required bool won}) async {
    _done = true;
    _timer?.cancel();
    SoundService.instance.play(won ? Sfx.win : Sfx.error,
        haptic: won ? HapticKind.heavy : HapticKind.medium);
    final stars = won ? _stars() : 0;
    final store = context.read<PlayerStore>();
    final score = won
        ? max(0, 1000 - _mistakes * 100 - _hintsUsed * 80 - _seconds)
        : 0;
    final outcome = store.recordLevel(
      Games.sudoku,
      widget.level,
      stars,
      score: score,
      baseReward: 35,
    );
    if (!mounted) return;
    final action = await showLevelCompleteDialog(
      context,
      won: won,
      outcome: outcome,
      hasNext: widget.level + 1 < _givensByLevel.length,
      subtitle: won
          ? '$_mistakes mistakes • $_hintsUsed hints • ${_fmt(_seconds)}'
          : 'Too many mistakes. Try again!',
    );
    if (!mounted) return;
    switch (action) {
      case LevelDialogAction.replay:
        _start();
      case LevelDialogAction.next:
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SudokuScreen(level: widget.level + 1),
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
        title: Text('Sudoku · Level ${widget.level + 1}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: CoinPill(coins: store.coins)),
          ),
        ],
      ),
      body: _generating
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      StatChip(
                        icon: Icons.favorite_rounded,
                        label: 'Mistakes',
                        value: '$_mistakes/$_maxMistakes',
                        color: AppColors.danger,
                      ),
                      StatChip(
                        icon: Icons.timer_outlined,
                        label: 'Time',
                        value: _fmt(_seconds),
                      ),
                      StatChip(
                        icon: Icons.lightbulb_outline,
                        label: 'Hints',
                        value: '$_hintsUsed',
                        color: AppColors.accent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildGrid(),
                  const SizedBox(height: 16),
                  _buildControls(),
                  const SizedBox(height: 12),
                  _buildNumberPad(),
                ],
              ),
            ),
    );
  }

  Widget _buildGrid() {
    final selectedVal =
        _selected != null && _cells[_selected!] != 0 ? _cells[_selected!] : null;
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.textMuted.withValues(alpha: .4), width: 2),
        ),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 9,
          ),
          itemCount: 81,
          itemBuilder: (context, i) =>
              _buildCell(i, selectedVal),
        ),
      ),
    );
  }

  Widget _buildCell(int i, int? selectedVal) {
    final row = i ~/ 9, col = i % 9;
    final value = _cells[i];
    final isSelected = _selected == i;
    final inPeer = _selected != null &&
        (_selected! ~/ 9 == row ||
            _selected! % 9 == col ||
            ((_selected! ~/ 9) ~/ 3 == row ~/ 3 &&
                (_selected! % 9) ~/ 3 == col ~/ 3));
    final sameValue = selectedVal != null && value == selectedVal;
    final isError = value != 0 && !_fixed[i] && value != _puzzle.solution[i];

    Color bg;
    if (isSelected) {
      bg = AppColors.primary.withValues(alpha: .55);
    } else if (sameValue) {
      bg = AppColors.primary.withValues(alpha: .22);
    } else if (inPeer) {
      bg = AppColors.primary.withValues(alpha: .08);
    } else {
      bg = AppColors.surface;
    }

    return GestureDetector(
      onTap: () => _selectCell(i),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            right: BorderSide(
              color: AppColors.textMuted
                  .withValues(alpha: (col % 3 == 2 && col != 8) ? .55 : .15),
              width: (col % 3 == 2 && col != 8) ? 2 : 0.5,
            ),
            bottom: BorderSide(
              color: AppColors.textMuted
                  .withValues(alpha: (row % 3 == 2 && row != 8) ? .55 : .15),
              width: (row % 3 == 2 && row != 8) ? 2 : 0.5,
            ),
          ),
        ),
        alignment: Alignment.center,
        child: value != 0
            ? Text(
                '$value',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: _fixed[i] ? FontWeight.w900 : FontWeight.w600,
                  color: isError
                      ? AppColors.danger
                      : _fixed[i]
                          ? AppColors.textPrimary
                          : AppColors.primary,
                ),
              )
            : _buildNotes(i),
      ),
    );
  }

  Widget _buildNotes(int i) {
    if (_notes[i].isEmpty) return const SizedBox.shrink();
    return GridView.count(
      crossAxisCount: 3,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: List.generate(9, (n) {
        final num = n + 1;
        return Center(
          child: Text(
            _notes[i].contains(num) ? '$num' : '',
            style: const TextStyle(
              fontSize: 8,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }),
    );
  }

  Widget _buildControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _ActionButton(
          icon: Icons.backspace_outlined,
          label: 'Erase',
          onTap: _erase,
        ),
        _ActionButton(
          icon: _noteMode ? Icons.edit : Icons.edit_outlined,
          label: 'Notes',
          active: _noteMode,
          onTap: () => setState(() => _noteMode = !_noteMode),
        ),
        _ActionButton(
          icon: Icons.lightbulb_outline,
          label: 'Hint ($_hintCost)',
          onTap: _hint,
        ),
        _ActionButton(
          icon: Icons.refresh_rounded,
          label: 'New',
          onTap: _start,
        ),
      ],
    );
  }

  Widget _buildNumberPad() {
    return Row(
      children: List.generate(9, (n) {
        final num = n + 1;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: GestureDetector(
              onTap: () => _input(num),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$num',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: active ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
