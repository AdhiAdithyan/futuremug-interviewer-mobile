import 'package:futuremug_interviewer/core/utils/json_read.dart';

/// The signed-in panel member (`panel` in login and `/me`).
class Panel {
  const Panel({
    required this.interviewerId,
    required this.name,
    required this.nickname,
    required this.email,
    required this.whatsapp,
    required this.verified,
  });

  factory Panel.fromJson(Map<String, dynamic> json) => Panel(
        interviewerId: JsonRead.intOr(json['interviewer_id']),
        name: JsonRead.string(json['name']),
        nickname: JsonRead.stringOrNull(json['nickname']),
        email: JsonRead.string(json['email']),
        whatsapp: JsonRead.stringOrNull(json['whatsapp']),
        verified: JsonRead.boolean(json['verified']),
      );

  final int interviewerId;
  final String name;
  final String? nickname;
  final String email;
  final String? whatsapp;

  /// Unverified panels can sign in but get no requests yet.
  final bool verified;

  String get displayName =>
      (nickname != null && nickname!.isNotEmpty) ? nickname! : name;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  Map<String, dynamic> toJson() => {
        'interviewer_id': interviewerId,
        'name': name,
        'nickname': nickname,
        'email': email,
        'whatsapp': whatsapp,
        'verified': verified,
      };
}

/// `GET /me`.
class MeSummary {
  const MeSummary({
    required this.panel,
    required this.openRequests,
    required this.unreadNotifications,
    required this.pushEnabled,
  });

  factory MeSummary.fromJson(Map<String, dynamic> json) => MeSummary(
        panel: Panel.fromJson(
          (json['panel'] as Map<String, dynamic>?) ?? const {},
        ),
        openRequests: JsonRead.intOr(json['open_requests']),
        unreadNotifications: JsonRead.intOr(json['unread_notifications']),
        pushEnabled: JsonRead.boolean(json['push_enabled']),
      );

  final Panel panel;
  final int openRequests;
  final int unreadNotifications;
  final bool pushEnabled;
}
