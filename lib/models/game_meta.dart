import 'package:flutter/material.dart';
import '../theme.dart';

/// Static description of one playable game in the catalogue.
class GameMeta {
  final String id;
  final String title;
  final String tagline;
  final IconData icon;
  final List<Color> colors;
  final int levelCount;

  const GameMeta({
    required this.id,
    required this.title,
    required this.tagline,
    required this.icon,
    required this.colors,
    required this.levelCount,
  });
}

/// The catalogue of games. Ids are used as keys in [PlayerStore].
class Games {
  static const String game2048 = '2048';
  static const String memory = 'memory';
  static const String sudoku = 'sudoku';

  static const List<GameMeta> all = [
    GameMeta(
      id: game2048,
      title: '2048',
      tagline: 'Slide & merge to the target tile',
      icon: Icons.grid_4x4,
      colors: [Color(0xFFFF8A65), Color(0xFFE65100)],
      levelCount: 8,
    ),
    GameMeta(
      id: memory,
      title: 'Memory Match',
      tagline: 'Flip cards & find every pair',
      icon: Icons.style,
      colors: [Color(0xFF4FC3F7), Color(0xFF0277BD)],
      levelCount: 8,
    ),
    GameMeta(
      id: sudoku,
      title: 'Sudoku',
      tagline: 'Fill the grid with pure logic',
      icon: Icons.apps,
      colors: [Color(0xFF81C784), Color(0xFF2E7D32)],
      levelCount: 8,
    ),
  ];

  static GameMeta byId(String id) => all.firstWhere((g) => g.id == id);
}

/// Gradient helper used by cards and headers.
LinearGradient gradientOf(List<Color> colors) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors,
    );

/// Fallback gradient.
const LinearGradient kPrimaryGradient = AppColors.primaryGradient;
