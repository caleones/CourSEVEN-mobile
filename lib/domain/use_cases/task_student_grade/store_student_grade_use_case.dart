import '../../models/task_student_grade.dart';
import '../../repositories/task_student_grade_repository.dart';

class StoreStudentGradeUseCase {
  final TaskStudentGradeRepository repository;
  final Future<String> Function() getAccessToken;

  StoreStudentGradeUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskStudentGrade> execute({
    required String taskId,
    required String studentId,
    required String submissionId,
    required double teacherComponent,
    required double peerComponent,
    required double finalGrade,
  }) async {
    final token = await getAccessToken();

    final existing = await repository.listStudentGrades(
      accessToken: token,
      filters: {
        'task_id': taskId,
        'student_id': studentId,
      },
    );

    if (existing.isNotEmpty) {
      final target = existing.first;
      return repository.updateStudentGrade(
        target.id,
        {
          'submission_id': submissionId,
          'teacher_component': teacherComponent,
          'peer_component': peerComponent,
          'final_grade': finalGrade,
          'calculated_at': DateTime.now().toIso8601String(),
        },
        accessToken: token,
      );
    }

    final grade = TaskStudentGrade(
      id: '',
      taskId: taskId,
      studentId: studentId,
      submissionId: submissionId,
      teacherComponent: teacherComponent,
      peerComponent: peerComponent,
      finalGrade: finalGrade,
      calculatedAt: DateTime.now(),
    );

    return repository.createStudentGrade(grade, accessToken: token);
  }
}
