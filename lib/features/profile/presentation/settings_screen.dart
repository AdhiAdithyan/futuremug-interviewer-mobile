import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/config/app_config.dart';
import 'package:futuremug_interviewer/core/config/device_identity.dart';
import 'package:futuremug_interviewer/core/push/push_service.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';
import 'package:futuremug_interviewer/features/authentication/data/auth_repository.dart';
import 'package:futuremug_interviewer/shared/widgets/app_snackbar.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/detail_widgets.dart';
import 'package:futuremug_interviewer/shared/widgets/state_views.dart';
import 'package:go_router/go_router.dart';

/// Notifications on/off (push-token register / remove), app info, log out.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _savingPush = false;

  Future<void> _setPush(bool on) async {
    setState(() => _savingPush = true);
    final repo = ref.read(authRepositoryProvider);
    try {
      if (on) {
        final token = await ref.read(pushServiceProvider).currentToken();
        final isMock = ref.read(appConfigProvider).isMock;
        if (token == null && !isMock) {
          if (mounted) {
            AppSnackbar.showError(
              context,
              'Notifications are not available. Check that they are allowed '
              'for Futuremug in your phone settings.',
            );
          }
          return;
        }
        await repo.registerPushToken(token ?? 'mock-token');
      } else {
        await repo.unregisterPushToken();
      }
      ref.invalidate(meProvider);
    } on Object catch (e) {
      if (mounted) AppSnackbar.showError(context, AppSnackbar.messageOf(e));
    } finally {
      if (mounted) setState(() => _savingPush = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Log out?',
      message:
          'You will stop receiving interview alerts on this device '
          'until you sign in again.',
      confirmLabel: 'Log out',
      destructive: true,
    );
    if (ok) await ref.read(authControllerProvider.notifier).signOut();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.profile);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final me = ref.watch(meProvider);
    final device = ref.watch(deviceIdentityProvider);
    final env = ref.watch(appConfigProvider).environment.name;
    final pushOn = me.valueOrNull?.pushEnabled ?? false;
    final top = MediaQuery.paddingOf(context).top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            GradientHeader(
              padding: EdgeInsets.fromLTRB(8, top + 8, 20, 24),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    color: Colors.white,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: _back,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Settings',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Alerts, app info and account',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            MaxWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _GroupLabel('Notifications'),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _SettingsRow(
                        icon: pushOn
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_off_outlined,
                        color: pushOn ? AppColors.success : AppColors.textMuted,
                        title: 'Interview alerts',
                        subtitle: pushOn
                            ? 'On · new requests, new times and attendance '
                                  'reminders'
                            : 'Off · you will not get push alerts',
                        trailing: _savingPush
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                ),
                              )
                            : Switch(
                                value: pushOn,
                                onChanged: !me.hasValue ? null : _setPush,
                              ),
                        onTap: _savingPush || !me.hasValue
                            ? null
                            : () => _setPush(!pushOn),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const _GroupLabel('About'),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _SettingsRow(
                            icon: Icons.info_outline_rounded,
                            color: AppColors.primary,
                            title: 'App version',
                            subtitle: env == 'prod'
                                ? device.appVersion
                                : '${device.appVersion} · $env',
                          ),
                          const _TileDivider(),
                          const _SettingsRow(
                            icon: Icons.support_agent_rounded,
                            color: AppColors.violet,
                            title: 'Need help?',
                            subtitle:
                                'Contact the futuremug team to change '
                                'your details',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const _GroupLabel('Account'),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _SettingsRow(
                        icon: Icons.logout_rounded,
                        color: AppColors.error,
                        title: 'Log out',
                        titleColor: AppColors.error,
                        subtitle: 'Sign out of this device',
                        trailing: const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textMuted,
                          ),
                        ),
                        onTap: _logout,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      'futuremug Interviewer',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icon + title + wrapping subtitle + optional trailing control.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.titleColor,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Color? titleColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 14, trailing == null ? 16 : 8, 14),
        child: Row(
          children: [
            IconTile(icon: icon, color: color, size: 42),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

class _TileDivider extends StatelessWidget {
  const _TileDivider();

  @override
  Widget build(BuildContext context) => const Divider(
    height: 1,
    thickness: 1,
    indent: 72,
    color: AppColors.border,
  );
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 10),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall,
    ),
  );
}
