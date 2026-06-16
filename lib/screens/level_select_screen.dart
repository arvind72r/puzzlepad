import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../games/game_launcher.dart';
import '../models/game_meta.dart';
import '../services/player_store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class LevelSelectScreen extends StatelessWidget {
  final GameMeta game;
  const LevelSelectScreen({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlayerStore>();

    return GradientScaffold(
      appBar: AppBar(
        title: Text(game.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: CoinPill(coins: store.coins)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                game.tagline,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ),
            Expanded(
              child: GridView.builder(
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 1,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                ),
                itemCount: game.levelCount,
                itemBuilder: (context, i) {
                  final unlocked = store.isLevelUnlocked(game.id, i);
                  final stars = store.starsFor(game.id, i);
                  return _LevelTile(
                    game: game,
                    level: i,
                    unlocked: unlocked,
                    stars: stars,
                    onTap: unlocked
                        ? () => launchLevel(context, game.id, i)
                        : null,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  final GameMeta game;
  final int level;
  final bool unlocked;
  final int stars;
  final VoidCallback? onTap;

  const _LevelTile({
    required this.game,
    required this.level,
    required this.unlocked,
    required this.stars,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final completed = stars > 0;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: unlocked ? gradientOf(game.colors) : null,
          color: unlocked ? null : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: completed
              ? Border.all(color: AppColors.accent, width: 2)
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!unlocked)
              Icon(Icons.lock_rounded,
                  color: AppColors.textMuted.withValues(alpha: .6), size: 28)
            else
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${level + 1}',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  StarRow(earned: stars, size: 14),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
