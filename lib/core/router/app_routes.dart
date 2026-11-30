/// Every route path in one place. Use these, never string literals.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String forceUpdate = '/update';

  // Main tabs
  static const String dashboard = '/dashboard';
  static const String requests = '/requests';
  static const String interviews = '/interviews';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String settings = '/profile/settings';

  static String requestDetail(int id) => '$requests/$id';
  static String interviewDetail(int id) => '$interviews/$id';
}
