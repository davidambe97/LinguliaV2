/// Structured local / FCM notification payloads for deep-link routing.
class NotificationPayloads {
  const NotificationPayloads._();

  static const vocab = 'lingulia://vocab';
  static const retentionDue = 'lingulia://retention/due';
  static const weeklyPuzzle = 'lingulia://weekly';
  static const streak = 'lingulia://streak';
  static const home = 'lingulia://home';

  static String continueSession(String kind, {String? sessionId}) {
    final sid = (sessionId == null || sessionId.isEmpty)
        ? ''
        : '?sessionId=${Uri.encodeQueryComponent(sessionId)}';
    return 'lingulia://continue/$kind$sid';
  }

  static NotificationRoute? parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final value = raw.trim();
    if (value == vocab || value == 'instant_notification') {
      return const NotificationRoute(type: NotificationRouteType.vocab);
    }
    if (value == retentionDue) {
      return const NotificationRoute(type: NotificationRouteType.retentionDue);
    }
    if (value == weeklyPuzzle) {
      return const NotificationRoute(type: NotificationRouteType.weeklyPuzzle);
    }
    if (value == streak) {
      return const NotificationRoute(type: NotificationRouteType.streak);
    }
    if (value == home) {
      return const NotificationRoute(type: NotificationRouteType.home);
    }

    final uri = Uri.tryParse(value);
    if (uri == null) return null;
    if (uri.scheme != 'lingulia') return null;

    if (uri.host == 'continue' ||
        (uri.host.isEmpty && uri.pathSegments.isNotEmpty && uri.pathSegments.first == 'continue')) {
      final segments = uri.pathSegments;
      final kind = uri.host == 'continue'
          ? (segments.isNotEmpty ? segments.first : '')
          : (segments.length >= 2 ? segments[1] : '');
      if (kind.isEmpty) {
        return const NotificationRoute(type: NotificationRouteType.home);
      }
      return NotificationRoute(
        type: NotificationRouteType.continueSession,
        sessionKind: kind,
        sessionId: uri.queryParameters['sessionId'],
      );
    }

    switch (uri.host) {
      case 'vocab':
        return const NotificationRoute(type: NotificationRouteType.vocab);
      case 'retention':
        return const NotificationRoute(type: NotificationRouteType.retentionDue);
      case 'weekly':
        return const NotificationRoute(type: NotificationRouteType.weeklyPuzzle);
      case 'streak':
        return const NotificationRoute(type: NotificationRouteType.streak);
      case 'home':
        return const NotificationRoute(type: NotificationRouteType.home);
    }
    return null;
  }
}

enum NotificationRouteType {
  vocab,
  retentionDue,
  continueSession,
  weeklyPuzzle,
  streak,
  home,
}

class NotificationRoute {
  const NotificationRoute({
    required this.type,
    this.sessionKind,
    this.sessionId,
  });

  final NotificationRouteType type;
  final String? sessionKind;
  final String? sessionId;
}
