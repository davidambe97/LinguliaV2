import 'package:cloud_firestore/cloud_firestore.dart';

/// User vocabulary collection / language list.
///
/// Today language lists are SharedPreferences + `{CODE}phrases` collections.
/// Proposed path: `users/{uid}/collections/{collectionId}`.
class VocabCollection {
  const VocabCollection({
    required this.id,
    required this.name,
    this.languageCode,
    this.description,
    this.createdAt,
    this.updatedAt,
    this.isDefault = false,
  });

  final String id;
  final String name;

  /// ISO-ish code (`ES`, `FR`) or `General`.
  final String? languageCode;
  final String? description;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isDefault;

  factory VocabCollection.general() => const VocabCollection(
        id: 'general',
        name: 'General',
        languageCode: 'General',
        isDefault: true,
      );

  factory VocabCollection.fromLanguageCode(String code) {
    return VocabCollection(
      id: code.toLowerCase(),
      name: code,
      languageCode: code,
    );
  }

  factory VocabCollection.fromFirestore(String id, Map<String, dynamic> data) {
    return VocabCollection(
      id: id,
      name: (data['name'] as String?) ?? id,
      languageCode: data['languageCode'] as String?,
      description: data['description'] as String?,
      createdAt: _readDate(data['createdAt']),
      updatedAt: _readDate(data['updatedAt']),
      isDefault: data['isDefault'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      if (languageCode != null) 'languageCode': languageCode,
      if (description != null) 'description': description,
      'isDefault': isDefault,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
    };
  }

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
