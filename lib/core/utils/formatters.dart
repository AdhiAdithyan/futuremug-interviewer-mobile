import 'package:intl/intl.dart';

/// Display formatting. API times carry an offset (+05:30); they are shown in
/// the device's time zone.
abstract final class Fmt {
  static final _day = DateFormat('EEE, d MMM');
  static final _dayYear = DateFormat('d MMM yyyy');
  static final _time = DateFormat('h:mm a');
  static final _money = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String day(DateTime d) => _day.format(d.toLocal());
  static String dayYear(DateTime d) => _dayYear.format(d.toLocal());
  static String time(DateTime d) => _time.format(d.toLocal());
  static String dayTime(DateTime d) => '${day(d)}, ${time(d)}';

  static String timeRange(DateTime start, DateTime end) =>
      '${time(start)} – ${time(end)}';

  static String money(num? amount) =>
      amount == null ? '—' : _money.format(amount);

  static String minutes(int? m) => m == null ? '—' : '$m min';

  /// "Today", "Tomorrow" or "Fri, 27 Nov".
  static String relativeDay(DateTime d, {DateTime? now}) {
    final local = d.toLocal();
    final today = _dateOnly(now ?? DateTime.now());
    final diff = _dateOnly(local).difference(today).inDays;
    return switch (diff) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => day(local),
    };
  }

  /// "Just now", "5 min ago", "3 h ago", or a date.
  static String ago(DateTime d, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(d.toLocal());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} d ago';
    return dayYear(d);
  }

  static String greeting({DateTime? now}) {
    final h = (now ?? DateTime.now()).hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}
