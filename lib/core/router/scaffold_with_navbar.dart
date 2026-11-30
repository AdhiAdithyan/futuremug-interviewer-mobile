import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/features/notifications/application/notifications_controller.dart';
import 'package:futuremug_interviewer/features/requests/application/requests_controller.dart';
import 'package:go_router/go_router.dart';

/// Bottom navigation: Dashboard · Requests · Interviews · Notifications ·
/// Profile. Each tab keeps its own stack.
class ScaffoldWithNavBar extends ConsumerWidget {
  const ScaffoldWithNavBar({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider);
    final openRequests =
        ref.watch(requestsControllerProvider).valueOrNull?.length ?? 0;

    Widget badge(IconData icon, int count) => Badge(
          isLabelVisible: count > 0,
          label: Text(count > 99 ? '99+' : '$count'),
          child: Icon(icon),
        );

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Color(0x120F172A),
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: badge(Icons.assignment_outlined, openRequests),
            selectedIcon: badge(Icons.assignment_rounded, openRequests),
            label: 'Requests',
          ),
          const NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event_rounded),
            label: 'Interviews',
          ),
          NavigationDestination(
            icon: badge(Icons.notifications_outlined, unread),
            selectedIcon: badge(Icons.notifications_rounded, unread),
            label: 'Alerts',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
      ),
    );
  }
}
