class LearningSpaceGroupMembership {
  final String id;
  final String groupId;
  final String studentId;
  final DateTime joinedAt;
  final bool isActive;

  const LearningSpaceGroupMembership({
    required this.id,
    required this.groupId,
    required this.studentId,
    required this.joinedAt,
    required this.isActive,
  });

  factory LearningSpaceGroupMembership.fromJson(Map<String, dynamic> json) {
    return LearningSpaceGroupMembership(
      id: json['_id'] as String,
      groupId: json['group_id'] as String,
      studentId: json['student_id'] as String,
      joinedAt: DateTime.parse(json['joined_at']),
      isActive: json['is_active'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'group_id': groupId,
      'student_id': studentId,
      'joined_at': joinedAt.toIso8601String(),
      'is_active': isActive,
    };
  }

  bool get isActiveMembership => isActive;

  LearningSpaceGroupMembership copyWith({
    String? id,
    String? groupId,
    String? studentId,
    DateTime? joinedAt,
    bool? isActive,
  }) {
    return LearningSpaceGroupMembership(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      studentId: studentId ?? this.studentId,
      joinedAt: joinedAt ?? this.joinedAt,
      isActive: isActive ?? this.isActive,
    );
  }

  bool belongsToStudent(String studentId) => this.studentId == studentId;

  @override
  String toString() {
    return 'LearningSpaceGroupMembership(id: $id, groupId: $groupId, studentId: $studentId)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is LearningSpaceGroupMembership &&
        other.id == id &&
        other.groupId == groupId &&
        other.studentId == studentId;
  }

  @override
  int get hashCode {
    return id.hashCode ^ groupId.hashCode ^ studentId.hashCode;
  }
}
