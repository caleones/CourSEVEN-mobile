import '../../repositories/task_student_grade_repository.dart';

class HasStudentGradesUseCase {
  HasStudentGradesUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  final TaskStudentGradeRepository repository;
  final Future<String?> Function() getAccessToken;

  Future<bool> execute({required String studentId}) async {
    if (studentId.isEmpty) {
      throw ArgumentError('studentId is required');
    }
    final token = await getAccessToken() ?? '';
    if (token.isEmpty) {
      throw StateError('No access token available');
    }
    final grades = await repository.listStudentGrades(
      accessToken: token,
      filters: {'student_id': studentId},
    );
    return grades.isNotEmpty;
  }
}
