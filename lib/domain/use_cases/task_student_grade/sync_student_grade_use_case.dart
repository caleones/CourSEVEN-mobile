import '../../models/task_student_grade.dart';
import 'calculate_final_grade_use_case.dart';
import 'store_student_grade_use_case.dart';

class SyncStudentGradeUseCase {
  final CalculateFinalGradeUseCase calculateFinalGrade;
  final StoreStudentGradeUseCase storeStudentGrade;

  SyncStudentGradeUseCase({
    required this.calculateFinalGrade,
    required this.storeStudentGrade,
  });

  Future<TaskStudentGrade> execute({
    required String taskId,
    required String studentId,
    String? groupId,
    double? professorGrade,
  }) async {
    final breakdown = await calculateFinalGrade.execute(
      taskId: taskId,
      studentId: studentId,
      groupId: groupId,
      professorGrade: professorGrade,
    );

    return storeStudentGrade.execute(
      taskId: taskId,
      studentId: studentId,
      submissionId: breakdown.submissionId,
      teacherComponent: breakdown.professorGrade,
      peerComponent: breakdown.peerScore,
      finalGrade: breakdown.finalGrade,
    );
  }
}
