import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/config/device_identity.dart';
import 'package:futuremug_interviewer/core/logging/app_logger.dart';
import 'package:futuremug_interviewer/core/router/app_router.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/features/app_version/app_version.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';

/// Checks the app version (API v1 §06) and reads the stored session, then
/// lets the router decide: update screen, login or dashboard.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final minimumSplash = Future<void>.delayed(const Duration(milliseconds: 800));
    try {
      final info = await ref.read(appVersionRepositoryProvider).check();
      ref.read(appVersionProvider.notifier).state = info;
    } on Object catch (error) {
      // Offline or server down: don't block the app on the version check.
      AppLogger.warning('Version check failed: $error');
    }
    await ref.read(authControllerProvider.notifier).ready;
    await minimumSplash;
    if (mounted) ref.read(startupDoneProvider.notifier).state = true;
  }

  @override
  Widget build(BuildContext context) {
    final version = ref.watch(deviceIdentityProvider).appVersion;
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.heroGradient),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.85, end: 1),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutBack,
                builder: (_, v, child) => Opacity(
                  opacity: ((v - 0.85) / 0.15).clamp(0, 1).toDouble(),
                  child: Transform.scale(scale: v, child: child),
                ),
                child: Semantics(
                  label: 'Futuremug logo',
                  child: Container(
                    width: 112,
                    height: 112,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 40,
                          offset: Offset(0, 16),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        'assets/icons/app_icon.png',
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.groups_rounded,
                          color: AppColors.primary,
                          size: 56,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'futuremug',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'PANEL',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 6,
                ),
              ),
              const Spacer(flex: 2),
              Semantics(
                label: 'Loading',
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'Version $version',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
