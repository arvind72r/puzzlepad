import 'package:flutter/material.dart';

import '../services/player_store.dart';
import '../theme.dart';

/// Outcome of pressing a button in the level-complete dialog.
enum LevelDialogAction { replay, next, home }

/// Shows the celebratory end-of-level sheet. Returns the chosen action.
Future<LevelDialogAction?> showLevelCompleteDialog(
  BuildContext context, {
  required bool won,
  required LevelOutcome outcome,
  required bool hasNext,
  String? subtitle,
}) {
  return showDialog<LevelDialogAction>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _LevelCompleteDialog(
      won: won,
      outcome: outcome,
      hasNext: hasNext,
      subtitle: subtitle,
    ),
  );
}

class _LevelCompleteDialog extends StatefulWidget {
  final bool won;
  final LevelOutcome outcome;
  final bool hasNext;
  final String? subtitle;

  const _LevelCompleteDialog({
    required this.won,
    required this.outcome,
    required this.hasNext,
    this.subtitle,
  });

  @override
  State<_LevelCompleteDialog> createState() => _LevelCompleteDialogState();
}

class _LevelCompleteDialogState extends State<_LevelCompleteDialog>
    with TickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.outcome;
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.won ? 'Level Complete!' : 'Out of Moves',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
            if (widget.subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                widget.subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ],
            const SizedBox(height: 20),
            if (widget.won) _AnimatedStars(controller: _ctrl, stars: o.stars),
            const SizedBox(height: 18),
            if (widget.won)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.monetization_on,
                        color: AppColors.accent, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      '+${o.coinsAwarded} coins',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (o.isNewBest) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: .2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'NEW BEST',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (o.newAchievements.isNotEmpty) ...[
              const SizedBox(height: 14),
              ...o.newAchievements.map(
                (a) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(a.icon, color: AppColors.accent, size: 18),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Unlocked: ${a.title}',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.pop(context, LevelDialogAction.home),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textMuted,
                      side: BorderSide(
                          color: AppColors.textMuted.withValues(alpha: .4)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Icon(Icons.home_rounded),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.pop(context, LevelDialogAction.replay),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Icon(Icons.refresh_rounded),
                  ),
                ),
                if (widget.won && widget.hasNext) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () =>
                          Navigator.pop(context, LevelDialogAction.next),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Next'),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedStars extends StatelessWidget {
  final AnimationController controller;
  final int stars;
  const _AnimatedStars({required this.controller, required this.stars});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (i) {
        final filled = i < stars;
        final interval = Interval(i * 0.2, i * 0.2 + 0.5, curve: Curves.elasticOut);
        return ScaleTransition(
          scale: CurvedAnimation(parent: controller, curve: interval),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Icon(
              filled ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 56,
              color: filled
                  ? AppColors.accent
                  : AppColors.textMuted.withValues(alpha: .35),
            ),
          ),
        );
      }),
    );
  }
}
