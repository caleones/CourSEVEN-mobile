import 'package:meta/meta.dart';

class TaskSubmissionStatus {
  static const String draft = 'draft';
  static const String submitted = 'submitted';
  static const String graded = 'graded';

  static bool isSubmitted(String value) =>
      value == submitted || value == graded;
}

@immutable
class TaskSubmission {
  final String id;
  final String taskId;
  final String? studentId;
  final String? groupId;

  final String status;
  final DateTime? submittedAt;
  final bool isDraft;
  final bool isEditing;
  final String? whoIsEditing;

  final double? teacherGrade;
  final String? teacherFeedback;

  final DateTime createdAt;
  final bool isActive;

  const TaskSubmission({
    required this.id,
    required this.taskId,
    this.studentId,
    this.groupId,
    required this.status,
    this.submittedAt,
    this.isDraft = true,
    this.isEditing = false,
    this.whoIsEditing,
    this.teacherGrade,
    this.teacherFeedback,
    required this.createdAt,
    this.isActive = true,
  });

  factory TaskSubmission.fromJson(Map<String, dynamic> json) {
    return TaskSubmission(
      id: json['_id'] as String,
      taskId: json['task_id'] as String,
      studentId: json['student_id'] as String?,
      groupId: json['group_id'] as String?,
      status: json['status'] as String,
      submittedAt: json['submitted_at'] == null
          ? null
          : DateTime.parse(json['submitted_at'] as String),
      isDraft: json['is_draft'] as bool? ?? _inferIsDraft(json['status']),
      isEditing: json['is_editing'] as bool? ?? false,
      whoIsEditing: json['who_is_editing'] as String?,
      teacherGrade: (json['teacher_grade'] as num?)?.toDouble(),
      teacherFeedback: json['teacher_feedback'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      isActive: json['is_active'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'task_id': taskId,
      'student_id': studentId,
      'group_id': groupId,
      'status': status,
      'submitted_at': submittedAt?.toIso8601String(),
      'is_draft': isDraft,
      'is_editing': isEditing,
      'who_is_editing': whoIsEditing,
      'teacher_grade': teacherGrade,
      'teacher_feedback': teacherFeedback,
      'created_at': createdAt.toIso8601String(),
      'is_active': isActive,
    };
  }

  bool get isActiveSubmission => isActive;
  bool get isSubmitted => TaskSubmissionStatus.isSubmitted(status);
  bool get isGraded => teacherGrade != null;
  bool get hasTeacherFeedback => (teacherFeedback?.trim().isNotEmpty ?? false);
  bool get hasEditingSemaphore =>
      isEditing && (whoIsEditing?.isNotEmpty ?? false);
  bool isLockedBy(String? userId) {
    if (userId == null || userId.isEmpty) return false;
    if (!isEditing) return false;
    if (whoIsEditing == null || whoIsEditing!.isEmpty) return false;
    return whoIsEditing != userId;
  }

  bool isLockedByCurrent(String? userId) {
    if (userId == null || userId.isEmpty) return false;
    return isEditing && whoIsEditing == userId;
  }

  String? get ownerId => groupId ?? studentId;

  TaskSubmission copyWith({
    String? id,
    String? taskId,
    String? studentId,
    String? groupId,
    String? status,
    DateTime? submittedAt,
    bool? isDraft,
    bool? isEditing,
    String? whoIsEditing,
    double? teacherGrade,
    String? teacherFeedback,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return TaskSubmission(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      studentId: studentId ?? this.studentId,
      groupId: groupId ?? this.groupId,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      isDraft: isDraft ?? this.isDraft,
      isEditing: isEditing ?? this.isEditing,
      whoIsEditing: whoIsEditing ?? this.whoIsEditing,
      teacherGrade: teacherGrade ?? this.teacherGrade,
      teacherFeedback: teacherFeedback ?? this.teacherFeedback,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  String toString() {
    return 'TaskSubmission(id: $id, taskId: $taskId, ownerId: ${ownerId ?? '-'}, status: $status, submittedAt: $submittedAt, isDraft: $isDraft, isEditing: $isEditing, whoIsEditing: ${whoIsEditing ?? '-'})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is TaskSubmission &&
        other.id == id &&
        other.taskId == taskId &&
        other.studentId == studentId &&
        other.groupId == groupId &&
        other.status == status &&
        other.submittedAt == submittedAt &&
        other.isDraft == isDraft &&
        other.isEditing == isEditing &&
        other.whoIsEditing == whoIsEditing &&
        other.teacherGrade == teacherGrade &&
        other.teacherFeedback == teacherFeedback &&
        other.createdAt == createdAt &&
        other.isActive == isActive;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        taskId.hashCode ^
        (studentId?.hashCode ?? 0) ^
        (groupId?.hashCode ?? 0) ^
        status.hashCode ^
        (submittedAt?.hashCode ?? 0) ^
        isDraft.hashCode ^
        isEditing.hashCode ^
        (whoIsEditing?.hashCode ?? 0) ^
        (teacherGrade?.hashCode ?? 0) ^
        (teacherFeedback?.hashCode ?? 0) ^
        createdAt.hashCode ^
        isActive.hashCode;
  }
}

bool _inferIsDraft(String? status) {
  if (status == null) return true;
  return status == TaskSubmissionStatus.draft;
}
