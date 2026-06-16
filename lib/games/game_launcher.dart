import 'package:flutter/material.dart';

import '../models/game_meta.dart';
import 'game_2048.dart';
import 'memory_match.dart';
import 'sudoku.dart';

/// Routes a (gameId, level) pair to the right game screen.
void launchLevel(BuildContext context, String gameId, int level) {
  Widget screen;
  switch (gameId) {
    case Games.game2048:
      screen = Game2048Screen(level: level);
    case Games.memory:
      screen = MemoryMatchScreen(level: level);
    case Games.sudoku:
      screen = SudokuScreen(level: level);
    default:
      return;
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
}
