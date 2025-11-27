import '../../models/task_submission.dart';
import '../../repositories/task_submission_repository.dart';

class GradeSubmissionUseCase {
  static const double _maxTeacherGrade = 5.0;

  final TaskSubmissionRepository repository;
  final Future<String> Function() getAccessToken;

  GradeSubmissionUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskSubmission> execute({
    required String submissionId,
    required double teacherGrade,
    String? teacherFeedback,
  }) async {
    if (teacherGrade.isNaN) {
      throw ArgumentError('La nota del profesor no puede ser NaN');
    }
    if (teacherGrade < 0 || teacherGrade > _maxTeacherGrade) {
      throw ArgumentError(
        'La nota del profesor debe estar entre 0 y $_maxTeacherGrade',
      );
    }

    final token = await getAccessToken();

    return repository.updateSubmission(
      submissionId,
      {
        'teacher_grade': teacherGrade,
        'teacher_feedback': teacherFeedback,
        'status': TaskSubmissionStatus.graded,
        'is_draft': false,
      },
      accessToken: token,
    );
  }
}
