import 'package:collection/collection.dart';

class ContentBlock {
  final String id;
  final String ownerType;
  final String ownerId;
  final String type;
  final int position;
  final Map<String, dynamic>
      data;
  final DateTime createdAt;
  final bool isActive;

  const ContentBlock({
    required this.id,
    required this.ownerType,
    required this.ownerId,
    required this.type,
    required this.position,
    required this.data,
    required this.createdAt,
    this.isActive = true,
  });

  factory ContentBlock.fromJson(Map<String, dynamic> json) {
    final type = (json['type'] ?? '').toString();
    final data = _normalizeDataForType(
      type,
      _parseData(json['data']),
    );
    return ContentBlock(
      id: json['_id'] as String,
      ownerType: json['owner_type'] as String,
      ownerId: json['owner_id'] as String,
      type: type,
      position: _parseInt(json['position']),
      data: data,
      createdAt: DateTime.parse(json['created_at']),
      isActive: json['is_active'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'owner_type': ownerType,
      'owner_id': ownerId,
      'type': type,
      'position': position,
      'data': data,
      'created_at': createdAt.toIso8601String(),
      'is_active': isActive,
    };
  }

  bool get isActiveBlock => isActive;

  ContentBlock copyWith({
    String? id,
    String? ownerType,
    String? ownerId,
    String? type,
    int? position,
    Map<String, dynamic>? data,
    DateTime? createdAt,
    bool? isActive,
  }) {
    final resolvedType = type ?? this.type;
    final resolvedData =
        data != null ? _normalizeDataForType(resolvedType, data) : this.data;
    return ContentBlock(
      id: id ?? this.id,
      ownerType: ownerType ?? this.ownerType,
      ownerId: ownerId ?? this.ownerId,
      type: resolvedType,
      position: position ?? this.position,
      data: resolvedData,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  String toString() {
    return 'ContentBlock(id: $id, ownerType: $ownerType, ownerId: $ownerId, type: $type, position: $position)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is ContentBlock &&
        other.id == id &&
        other.ownerType == ownerType &&
        other.ownerId == ownerId &&
        other.type == type &&
        other.position == position &&
        const DeepCollectionEquality().equals(other.data, data) &&
        other.createdAt == createdAt &&
        other.isActive == isActive;
  }

  @override
  int get hashCode {
    final dataHash = const DeepCollectionEquality().hash(data);
    return id.hashCode ^
        ownerType.hashCode ^
        ownerId.hashCode ^
        type.hashCode ^
        position.hashCode ^
        dataHash ^
        createdAt.hashCode ^
        isActive.hashCode;
  }
}

int _parseInt(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

Map<String, dynamic> _parseData(dynamic value) {
  if (value is Map<String, dynamic>) {
    return Map<String, dynamic>.from(value);
  }
  if (value is Map) {
    return value.map((key, dynamic v) => MapEntry(key.toString(), v));
  }
  return <String, dynamic>{};
}

Map<String, dynamic> _normalizeDataForType(
  String type,
  Map<String, dynamic> data,
) {
  if (type != 'text') {
    return data;
  }

  final markdownValue = data['markdown'];
  if (markdownValue is String) {
    return {'markdown': markdownValue};
  }

  final legacyContent = data['content'];
  if (legacyContent is String) {
    return {'markdown': legacyContent};
  }
  if (legacyContent != null) {
    return {'markdown': legacyContent.toString()};
  }

  return const {'markdown': ''};
}
