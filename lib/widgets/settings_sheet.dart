import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/player_store.dart';
import '../services/sound_service.dart';
import '../theme.dart';

/// Bottom sheet with sound / haptics toggles and a progress reset.
void showSettingsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _SettingsSheet(),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context) {
    final sound = context.watch<SoundService>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textMuted.withValues(alpha: .4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Settings',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            _ToggleTile(
              icon: Icons.volume_up_rounded,
              label: 'Sound effects',
              value: sound.soundOn,
              onChanged: (v) {
                sound.setSound(v);
                if (v) sound.tap();
              },
            ),
            _ToggleTile(
              icon: Icons.vibration_rounded,
              label: 'Haptics',
              value: sound.hapticsOn,
              onChanged: (v) {
                sound.setHaptics(v);
                if (v) sound.play(Sfx.tap, haptic: HapticKind.medium);
              },
            ),
            const SizedBox(height: 8),
            const Divider(color: AppColors.surfaceAlt),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.restart_alt_rounded,
                  color: AppColors.danger),
              title: const Text(
                'Reset progress',
                style: TextStyle(color: AppColors.danger),
              ),
              subtitle: const Text(
                'Clears stars, coins and achievements',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              onTap: () => _confirmReset(context),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmReset(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Reset everything?'),
        content: const Text(
          'This permanently deletes all progress. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await context.read<PlayerStore>().reset();
              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Reset',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Icon(icon, color: AppColors.primary),
      title: Text(
        label,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      value: value,
      activeThumbColor: AppColors.primary,
      onChanged: onChanged,
    );
  }
}
