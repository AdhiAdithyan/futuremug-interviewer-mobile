import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/config/app_config.dart';
import 'package:futuremug_interviewer/core/config/device_identity.dart';
import 'package:futuremug_interviewer/core/push/push_service.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';
import 'package:futuremug_interviewer/features/authentication/data/auth_repository.dart';
import 'package:futuremug_interviewer/shared/widgets/app_snackbar.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/state_views.dart';

/// Notifications on/off (push-token register / remove), app version.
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

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final device = ref.watch(deviceIdentityProvider);
    final env = ref.watch(appConfigProvider).environment.name;
    final pushOn = me.valueOrNull?.pushEnabled ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        titleTextStyle: Theme.of(context).textTheme.titleLarge,
      ),
      body: MaxWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _GroupLabel('Notifications'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: SwitchListTile(
                secondary: IconTile(
                  icon: pushOn
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_outlined,
                  color: pushOn ? AppColors.success : AppColors.textMuted,
                  size: 42,
                ),
                title: Text(
                  'Interview alerts',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                subtitle: Text(
                  'New requests, new times and attendance reminders',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: pushOn,
                onChanged:
                    _savingPush || !me.hasValue ? null : (v) => _setPush(v),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const _GroupLabel('About'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ListTile(
                leading: const IconTile(
                  icon: Icons.info_outline_rounded,
                  color: AppColors.primary,
                  size: 42,
                ),
                title: Text(
                  'App version',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                trailing: Text(
                  env == 'prod'
                      ? device.appVersion
                      : '${device.appVersion} · $env',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'You can log out from the home screen.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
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
