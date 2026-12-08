import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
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
    this.uid,
  });

  final String kind;
  final String? sessionId;
  final Map<String, dynamic> payload;
  final DateTime savedAt;

  /// Account that owns this snapshot (prevents cross-account restore).
  final String? uid;

  Map<String, dynamic> toJson() => {
        'kind': kind,
        if (sessionId != null) 'sessionId': sessionId,
        'payload': payload,
        'savedAt': savedAt.toIso8601String(),
        if (uid != null) 'uid': uid,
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
      uid: json['uid'] as String?,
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

/// SharedPreferences-backed [SessionStore], namespaced by Firebase uid.
class SharedPreferencesSessionStore implements SessionStore {
  SharedPreferencesSessionStore({
    SharedPreferences? prefs,
    FirebaseAuth? auth,
  })  : _prefs = prefs,
        _auth = auth ?? FirebaseAuth.instance;

  SharedPreferences? _prefs;
  final FirebaseAuth _auth;

  static const _prefix = 'lingulia_unfinished_session_';

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  String? get _uid => _auth.currentUser?.uid;

  String _key(String kind, {String? uid}) {
    final account = uid ?? _uid ?? 'guest';
    return '$_prefix${account}_$kind';
  }

  @override
  Future<void> saveUnfinished(SessionSnapshot snapshot) async {
    final prefs = await _ensurePrefs();
    final uid = snapshot.uid ?? _uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Cannot save unfinished session without a signed-in user');
    }
    final toStore = SessionSnapshot(
      kind: snapshot.kind,
      sessionId: snapshot.sessionId,
      payload: snapshot.payload,
      savedAt: snapshot.savedAt,
      uid: uid,
    );
    final ok = await prefs.setString(
      _key(snapshot.kind, uid: uid),
      jsonEncode(toStore.toJson()),
    );
    if (!ok) {
      throw StateError('Failed to persist unfinished session (${snapshot.kind})');
    }
  }

  @override
  Future<SessionSnapshot?> loadUnfinished(String kind) async {
    final uid = _uid;
    if (uid == null) return null;
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_key(kind, uid: uid));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final snap = SessionSnapshot.fromJson(map);
      if (snap.uid != null && snap.uid != uid) return null;
      return snap;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clearUnfinished(String kind) async {
    final uid = _uid;
    if (uid == null) return;
    final prefs = await _ensurePrefs();
    await prefs.remove(_key(kind, uid: uid));
  }

  @override
  Future<bool> hasUnfinished(String kind) async {
    return (await loadUnfinished(kind)) != null;
  }
}
