import 'package:flutter/material.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/core/utils/link_opener.dart';
import 'package:futuremug_interviewer/shared/widgets/app_snackbar.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';

/// Card with a section title, used on detail screens.
class DetailSection extends StatelessWidget {
  const DetailSection({
    super.key,
    required this.title,
    required this.children,
    this.icon,
  });

  final String title;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: AppColors.primary),
                const SizedBox(width: AppSpacing.sm),
              ],
              Text(
                title.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }
}

/// Icon tile + label + value row.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.color = AppColors.primary,
    this.maxLines,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  /// Limit the value to this many lines (ellipsis). Null = wrap freely.
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: maxLines == 1
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          IconTile(icon: icon, color: color, size: 38),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: maxLines,
                  overflow: maxLines == null ? null : TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact stat used in a row inside detail hero headers.
class HeroStat extends StatelessWidget {
  const HeroStat({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 2),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: Colors.white70),
              const SizedBox(height: 8),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
}

/// Briefing: comments, instructions and links (request & interview detail).
class BriefingSection extends StatelessWidget {
  const BriefingSection({
    super.key,
    this.comments,
    this.instructions,
    this.jdUrl,
    this.briefingVideoUrl,
    this.referenceUrl,
  });

  final String? comments;
  final String? instructions;
  final String? jdUrl;
  final String? briefingVideoUrl;
  final String? referenceUrl;

  @override
  Widget build(BuildContext context) {
    final links = <(String, IconData, String)>[
      if (jdUrl != null) ('Job description', Icons.description_outlined, jdUrl!),
      if (briefingVideoUrl != null)
        ('Briefing video', Icons.play_circle_outline, briefingVideoUrl!),
      if (referenceUrl != null) ('Reference', Icons.link, referenceUrl!),
    ];
    if (comments == null && instructions == null && links.isEmpty) {
      return const SizedBox.shrink();
    }
    return DetailSection(
      title: 'Briefing',
      icon: Icons.menu_book_rounded,
      children: [
        if (comments != null)
          InfoRow(
            icon: Icons.chat_bubble_outline,
            color: AppColors.violet,
            label: 'Comments to interviewer',
            value: comments!,
          ),
        if (instructions != null)
          InfoRow(
            icon: Icons.checklist_rounded,
            color: AppColors.accent,
            label: 'Instructions',
            value: instructions!,
          ),
        if (links.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final (label, icon, url) in links)
                ActionChip(
                  avatar: Icon(icon, size: 18, color: AppColors.primary),
                  backgroundColor: AppColors.primarySoft,
                  side: BorderSide.none,
                  label: Text(label),
                  onPressed: () async {
                    final ok = await LinkOpener.openExternal(url);
                    if (!ok && context.mounted) {
                      AppSnackbar.showError(context, 'Unable to open the link.');
                    }
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Asks for an optional reason (decline / can't join). Returns null if
/// cancelled, otherwise the (possibly empty) reason.
Future<String?> showReasonSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (_) => _ReasonSheet(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
    ),
  );
}

class _ReasonSheet extends StatefulWidget {
  const _ReasonSheet({
    required this.title,
    required this.message,
    required this.confirmLabel,
  });

  final String title;
  final String message;
  final String confirmLabel;

  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: IconTile(
              icon: Icons.edit_note_rounded,
              color: AppColors.error,
              size: 48,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(widget.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(
            widget.message,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _controller,
            maxLines: 3,
            maxLength: 250,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Reason (optional)',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                  ),
                  onPressed: () => Navigator.of(context).pop(_controller.text),
                  child: Text(widget.confirmLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Simple yes/no dialog. Returns true when confirmed.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: AppColors.error)
              : null,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
