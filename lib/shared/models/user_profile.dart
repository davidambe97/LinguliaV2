import 'package:cloud_firestore/cloud_firestore.dart';

/// User profile document at `users/{userId}`.
class UserProfile {
  const UserProfile({
    required this.id,
    this.email,
    this.displayName,
    this.photoUrl,
    this.createdAt,
    this.updatedAt,
    this.fcmToken,
  });

  final String id;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Legacy lone token field; prefer `users/{uid}/devices` later.
  final String? fcmToken;

  factory UserProfile.fromFirestore(String id, Map<String, dynamic>? data) {
    final map = data ?? const <String, dynamic>{};
    return UserProfile(
      id: id,
      email: map['email'] as String?,
      displayName: map['displayName'] as String?,
      photoUrl: map['photoUrl'] as String?,
      createdAt: _readDate(map['createdAt']),
      updatedAt: _readDate(map['updatedAt']),
      fcmToken: map['fcmToken'] as String?,
    );
  }

  Map<String, dynamic> toFirestore({bool includeTimestamps = true}) {
    final map = <String, dynamic>{
      if (email != null) 'email': email,
      if (displayName != null) 'displayName': displayName,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (fcmToken != null) 'fcmToken': fcmToken,
    };
    if (includeTimestamps) {
      map['updatedAt'] = FieldValue.serverTimestamp();
      if (createdAt == null) {
        map['createdAt'] = FieldValue.serverTimestamp();
      }
    }
    return map;
  }

  UserProfile copyWith({
    String? email,
    String? displayName,
    String? photoUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? fcmToken,
  }) {
    return UserProfile(
      id: id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
