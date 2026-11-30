import 'package:flutter/material.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';

enum ChipTone { info, success, warning, danger, neutral, primary }

/// Small coloured status pill with an optional icon.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.tone = ChipTone.neutral,
    this.icon,
  });

  final String label;
  final ChipTone tone;
  final IconData? icon;

  (Color, Color) get _colors => switch (tone) {
        ChipTone.info => (AppColors.info, AppColors.infoContainer),
        ChipTone.success => (AppColors.success, AppColors.successContainer),
        ChipTone.warning => (AppColors.warningDark, AppColors.warningContainer),
        ChipTone.danger => (AppColors.error, AppColors.errorContainer),
        ChipTone.primary => (AppColors.primary, AppColors.primaryContainer),
        ChipTone.neutral => (AppColors.textSecondary, AppColors.neutralContainer),
      };

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = _colors;
    return Semantics(
      label: 'Status: $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(40),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
