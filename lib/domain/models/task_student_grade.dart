class TaskStudentGrade {
  final String id;
  final String taskId;
  final String studentId;
  final String submissionId;

  final double teacherComponent;
  final double peerComponent;
  final double finalGrade;

  final DateTime calculatedAt;

  const TaskStudentGrade({
    required this.id,
    required this.taskId,
    required this.studentId,
    required this.submissionId,
    required this.teacherComponent,
    required this.peerComponent,
    required this.finalGrade,
    required this.calculatedAt,
  });

  factory TaskStudentGrade.fromJson(Map<String, dynamic> json) {
    return TaskStudentGrade(
      id: json['_id'] as String,
      taskId: json['task_id'] as String,
      studentId: json['student_id'] as String,
      submissionId: json['submission_id'] as String,
      teacherComponent: (json['teacher_component'] as num).toDouble(),
      peerComponent: (json['peer_component'] as num).toDouble(),
      finalGrade: (json['final_grade'] as num).toDouble(),
      calculatedAt: DateTime.parse(json['calculated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'task_id': taskId,
      'student_id': studentId,
      'submission_id': submissionId,
      'teacher_component': teacherComponent,
      'peer_component': peerComponent,
      'final_grade': finalGrade,
      'calculated_at': calculatedAt.toIso8601String(),
    };
  }

  double get totalComponent => teacherComponent + peerComponent;
  bool get hasPeerContribution => peerComponent > 0;
  bool get hasTeacherContribution => teacherComponent > 0;

  double teacherRatio(double taskTeacherRatio) =>
      taskTeacherRatio == 0 ? 0 : teacherComponent / taskTeacherRatio;

  double peerRatio(double taskPeerRatio) =>
      taskPeerRatio == 0 ? 0 : peerComponent / taskPeerRatio;

  TaskStudentGrade copyWith({
    String? id,
    String? taskId,
    String? studentId,
    String? submissionId,
    double? teacherComponent,
    double? peerComponent,
    double? finalGrade,
    DateTime? calculatedAt,
  }) {
    return TaskStudentGrade(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      studentId: studentId ?? this.studentId,
      submissionId: submissionId ?? this.submissionId,
      teacherComponent: teacherComponent ?? this.teacherComponent,
      peerComponent: peerComponent ?? this.peerComponent,
      finalGrade: finalGrade ?? this.finalGrade,
      calculatedAt: calculatedAt ?? this.calculatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is TaskStudentGrade &&
        other.id == id &&
        other.taskId == taskId &&
        other.studentId == studentId &&
        other.submissionId == submissionId &&
        other.teacherComponent == teacherComponent &&
        other.peerComponent == peerComponent &&
        other.finalGrade == finalGrade &&
        other.calculatedAt == calculatedAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        taskId.hashCode ^
        studentId.hashCode ^
        submissionId.hashCode ^
        teacherComponent.hashCode ^
        peerComponent.hashCode ^
        finalGrade.hashCode ^
        calculatedAt.hashCode;
  }
}
