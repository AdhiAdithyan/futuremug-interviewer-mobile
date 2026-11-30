import 'package:url_launcher/url_launcher.dart';

/// Opens links in the system browser (Chrome / Safari), never a WebView,
/// so the interview's camera and microphone work (API v1 §05).
abstract final class LinkOpener {
  /// Returns false if the link is invalid or nothing could open it.
  static Future<bool> openExternal(String? url) async {
    if (url == null) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return false;
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
