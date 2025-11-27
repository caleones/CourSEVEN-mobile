int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.round();
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

class LearningSpaceGroup {
  final String id;
  final String learningSpaceId;
  final String name;
  final String? description;
  final int maxMembers;

  final DateTime createdAt;
  final String createdBy;
  final bool isActive;

  const LearningSpaceGroup({
    required this.id,
    required this.learningSpaceId,
    required this.name,
    this.description,
    required this.maxMembers,
    required this.createdAt,
    required this.createdBy,
    required this.isActive,
  });

  factory LearningSpaceGroup.fromJson(Map<String, dynamic> json) {
    final createdAtRaw = json['created_at'] as String?;
    return LearningSpaceGroup(
      id: json['_id'] as String,
      learningSpaceId: json['learning_space_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      maxMembers: _parseInt(json['max_members']),
      createdAt:
          createdAtRaw != null ? DateTime.parse(createdAtRaw) : DateTime.now(),
      createdBy: json['created_by'] as String,
      isActive: json['is_active'] as bool,
    );
  }

  bool get isActiveGroup => isActive;

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'learning_space_id': learningSpaceId,
      'name': name,
      'description': description,
      'max_members': maxMembers,
      'created_by': createdBy,
      'is_active': isActive,
    };
  }

  bool get hasCapacityLimit => maxMembers > 0;
  bool canAcceptMembers(int currentMembers) =>
      !hasCapacityLimit || currentMembers < maxMembers;

  LearningSpaceGroup copyWith({
    String? id,
    String? learningSpaceId,
    String? name,
    String? description,
    int? maxMembers,
    DateTime? createdAt,
    String? createdBy,
    bool? isActive,
  }) {
    return LearningSpaceGroup(
      id: id ?? this.id,
      learningSpaceId: learningSpaceId ?? this.learningSpaceId,
      name: name ?? this.name,
      description: description ?? this.description,
      maxMembers: maxMembers ?? this.maxMembers,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  String toString() {
    return 'LearningSpaceGroup(id: $id, learningSpaceId: $learningSpaceId, name: $name)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is LearningSpaceGroup &&
        other.id == id &&
        other.learningSpaceId == learningSpaceId &&
        other.name == name;
  }

  @override
  int get hashCode {
    return id.hashCode ^ learningSpaceId.hashCode ^ name.hashCode;
  }
}
