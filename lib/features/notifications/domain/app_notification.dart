import 'package:futuremug_interviewer/core/utils/json_read.dart';

/// Push / feed types (API v1 §03).
enum NotificationType {
  newRequest('new_request'),
  requestUpdated('request_updated'),
  confirmAttendance('confirm_attendance'),
  requestClosed('request_closed'),
  unknown('');

  const NotificationType(this.apiValue);
  final String apiValue;

  static NotificationType parse(Object? v) => NotificationType.values
      .firstWhere((t) => t.apiValue == v, orElse: () => unknown);
}

/// An item of `GET /notifications`.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.read,
    this.createdAt,
    this.requestId,
    this.interviewId,
    this.data = const {},
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] as Map<String, dynamic>?) ?? const {};
    return AppNotification(
      id: JsonRead.intOr(json['id']),
      type: NotificationType.parse(json['type']),
      title: JsonRead.string(json['title']),
      body: JsonRead.string(json['body']),
      read: JsonRead.boolean(json['read']),
      createdAt: JsonRead.dateOrNull(json['created_at']),
      requestId:
          JsonRead.intOrNull(json['request_id'] ?? data['request_id']),
      interviewId:
          JsonRead.intOrNull(json['interview_id'] ?? data['interview_id']),
      data: data,
    );
  }

  final int id;
  final NotificationType type;
  final String title;
  final String body;
  final bool read;
  final DateTime? createdAt;
  final int? requestId;
  final int? interviewId;
  final Map<String, dynamic> data;

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        type: type,
        title: title,
        body: body,
        read: read ?? this.read,
        createdAt: createdAt,
        requestId: requestId,
        interviewId: interviewId,
        data: data,
      );
}

class NotificationPage {
  const NotificationPage({
    required this.notifications,
    required this.hasMore,
    required this.unread,
  });

  final List<AppNotification> notifications;
  final bool hasMore;
  final int unread;
}
