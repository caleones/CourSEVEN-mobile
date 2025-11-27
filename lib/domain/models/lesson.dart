int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.round();
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

class Lesson {
  final String id;
  final String learningSpaceId;
  final String title;
  final String description;
  final int position;
  final DateTime createdAt;
  final bool isActive;

  const Lesson({
    required this.id,
    required this.learningSpaceId,
    required this.title,
    required this.description,
    required this.position,
    required this.createdAt,
    this.isActive = true,
  });

  factory Lesson.fromJson(Map<String, dynamic> json) {
    return Lesson(
      id: json['_id'] as String,
      learningSpaceId: json['learning_space_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      position: _parseInt(json['position']),
      createdAt: DateTime.parse(json['created_at']),
      isActive: json['is_active'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'learning_space_id': learningSpaceId,
      'title': title,
      'description': description,
      'position': position,
      'created_at': createdAt.toIso8601String(),
      'is_active': isActive,
    };
  }

  bool get isActiveLesson => isActive;

  Lesson copyWith({
    String? id,
    String? learningSpaceId,
    String? title,
    String? description,
    int? position,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return Lesson(
      id: id ?? this.id,
      learningSpaceId: learningSpaceId ?? this.learningSpaceId,
      title: title ?? this.title,
      description: description ?? this.description,
      position: position ?? this.position,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  String toString() {
    return 'Lesson(id: $id, title: $title, learningSpaceId: $learningSpaceId)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Lesson &&
        other.id == id &&
        other.learningSpaceId == learningSpaceId &&
        other.title == title &&
        other.description == description &&
        other.position == position &&
        other.createdAt == createdAt &&
        other.isActive == isActive;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        learningSpaceId.hashCode ^
        title.hashCode ^
        description.hashCode ^
        position.hashCode ^
        createdAt.hashCode ^
        isActive.hashCode;
  }
}
