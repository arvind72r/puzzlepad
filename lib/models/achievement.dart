import 'package:flutter/material.dart';

/// A one-off unlockable goal. [test] is evaluated against the live store.
class Achievement {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final int coinReward;

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    this.coinReward = 50,
  });
}

/// All achievements available in the game.
class Achievements {
  static const List<Achievement> all = [
    Achievement(
      id: 'first_win',
      title: 'First Steps',
      description: 'Complete any level',
      icon: Icons.flag_rounded,
      coinReward: 25,
    ),
    Achievement(
      id: 'three_star',
      title: 'Perfectionist',
      description: 'Earn 3 stars on a level',
      icon: Icons.workspace_premium,
      coinReward: 50,
    ),
    Achievement(
      id: 'star_collector',
      title: 'Star Collector',
      description: 'Collect 25 stars in total',
      icon: Icons.auto_awesome,
      coinReward: 100,
    ),
    Achievement(
      id: 'rich',
      title: 'Coin Hoarder',
      description: 'Save up 500 coins',
      icon: Icons.savings,
      coinReward: 100,
    ),
    Achievement(
      id: 'master_2048',
      title: '2048 Master',
      description: 'Finish every 2048 level',
      icon: Icons.grid_4x4,
      coinReward: 150,
    ),
    Achievement(
      id: 'master_memory',
      title: 'Mind Like Steel',
      description: 'Finish every Memory level',
      icon: Icons.style,
      coinReward: 150,
    ),
    Achievement(
      id: 'master_sudoku',
      title: 'Logic Lord',
      description: 'Finish every Sudoku level',
      icon: Icons.apps,
      coinReward: 150,
    ),
    Achievement(
      id: 'completionist',
      title: 'Grandmaster',
      description: 'Earn 3 stars on every level',
      icon: Icons.emoji_events,
      coinReward: 500,
    ),
  ];

  static Achievement byId(String id) => all.firstWhere((a) => a.id == id);
}
