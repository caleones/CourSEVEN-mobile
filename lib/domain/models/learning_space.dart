int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.round();
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

double _parseDouble(dynamic value) {
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is String) {
    return double.tryParse(value) ?? 0;
  }
  return 0;
}

class LearningSpace {
  final String id;
  final String courseId;
  final String name;
  final String? description;
  final int position;
  final double weight;
  final String weightingMode;
  final DateTime createdAt;
  final bool isActive;
  final int lessonsCount;
  final int tasksCount;

  const LearningSpace({
    required this.id,
    required this.courseId,
    required this.name,
    this.description,
    required this.position,
    required this.weight,
    this.weightingMode = 'auto',
    required this.createdAt,
    this.isActive = true,
    this.lessonsCount = 0,
    this.tasksCount = 0,
  });

  factory LearningSpace.fromJson(Map<String, dynamic> json) {
    return LearningSpace(
      id: json['_id'] as String,
      courseId: json['course_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      position: _parseInt(json['position']),
      weight: _parseDouble(json['weight']),
      weightingMode: json['weighting_mode'] as String? ?? 'auto',
      createdAt: DateTime.parse(json['created_at']),
      isActive: json['is_active'] as bool,
      lessonsCount: _parseInt(json['lessons_count']),
      tasksCount: _parseInt(json['tasks_count']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'course_id': courseId,
      'name': name,
      'description': description,
      'position': position,
      'weight': weight,
      'weighting_mode': weightingMode,
      'created_at': createdAt.toIso8601String(),
      'is_active': isActive,
    };
  }

  bool get isActiveSpace => isActive;

  LearningSpace copyWith({
    String? id,
    String? courseId,
    String? name,
    String? description,
    int? position,
    double? weight,
    String? weightingMode,
    DateTime? createdAt,
    bool? isActive,
    int? lessonsCount,
    int? tasksCount,
  }) {
    return LearningSpace(
      id: id ?? this.id,
      courseId: courseId ?? this.courseId,
      name: name ?? this.name,
      description: description ?? this.description,
      position: position ?? this.position,
      weight: weight ?? this.weight,
      weightingMode: weightingMode ?? this.weightingMode,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
      lessonsCount: lessonsCount ?? this.lessonsCount,
      tasksCount: tasksCount ?? this.tasksCount,
    );
  }

  bool get hasDescription => (description?.trim().isNotEmpty ?? false);

  double weightedContribution(double courseTotal) =>
      (weight / 100) * courseTotal;

  @override
  String toString() {
    return 'LearningSpace(id: $id, name: $name, courseId: $courseId)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is LearningSpace &&
        other.id == id &&
        other.courseId == courseId &&
        other.name == name &&
        other.description == description &&
        other.position == position &&
        other.weight == weight &&
        other.weightingMode == weightingMode &&
        other.createdAt == createdAt &&
        other.isActive == isActive &&
        other.lessonsCount == lessonsCount &&
        other.tasksCount == tasksCount;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        courseId.hashCode ^
        name.hashCode ^
        (description?.hashCode ?? 0) ^
        position.hashCode ^
        weight.hashCode ^
        weightingMode.hashCode ^
        createdAt.hashCode ^
        isActive.hashCode ^
        lessonsCount.hashCode ^
        tasksCount.hashCode;
  }
}
