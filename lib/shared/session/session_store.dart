import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Kind keys for unfinished session restore (filled by later phases).
class SessionKinds {
  const SessionKinds._();

  static const review = 'review';
  static const game = 'game';
  static const practice = 'practice';
}

/// Serializable snapshot of an unfinished exercise / game / review.
class SessionSnapshot {
  const SessionSnapshot({
    required this.kind,
    this.sessionId,
    this.payload = const {},
    required this.savedAt,
  });

  final String kind;
  final String? sessionId;
  final Map<String, dynamic> payload;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
        'kind': kind,
        if (sessionId != null) 'sessionId': sessionId,
        'payload': payload,
        'savedAt': savedAt.toIso8601String(),
      };

  factory SessionSnapshot.fromJson(Map<String, dynamic> json) {
    return SessionSnapshot(
      kind: json['kind'] as String? ?? SessionKinds.review,
      sessionId: json['sessionId'] as String?,
      payload: Map<String, dynamic>.from(
        (json['payload'] as Map<String, dynamic>?) ?? const {},
      ),
      savedAt: DateTime.tryParse(json['savedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Local unfinished-session restore hooks (Phase 5 stub).
///
/// Prefer SharedPreferences (already a dependency). No SQLite / Hive stack.
abstract class SessionStore {
  Future<void> saveUnfinished(SessionSnapshot snapshot);

  Future<SessionSnapshot?> loadUnfinished(String kind);

  Future<void> clearUnfinished(String kind);

  Future<bool> hasUnfinished(String kind);
}

/// SharedPreferences-backed [SessionStore].
class SharedPreferencesSessionStore implements SessionStore {
  SharedPreferencesSessionStore({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  static const _prefix = 'lingulia_unfinished_session_';

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  String _key(String kind) => '$_prefix$kind';

  @override
  Future<void> saveUnfinished(SessionSnapshot snapshot) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_key(snapshot.kind), jsonEncode(snapshot.toJson()));
  }

  @override
  Future<SessionSnapshot?> loadUnfinished(String kind) async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_key(kind));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return SessionSnapshot.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clearUnfinished(String kind) async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_key(kind));
  }

  @override
  Future<bool> hasUnfinished(String kind) async {
    return (await loadUnfinished(kind)) != null;
  }
}
