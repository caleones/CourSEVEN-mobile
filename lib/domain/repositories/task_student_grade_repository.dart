import '../../core/services/roble_service.dart';
import '../models/task_student_grade.dart';
import 'roble_crud_repository.dart';

class TaskStudentGradeRepository extends RobleCrudRepository<TaskStudentGrade> {
  TaskStudentGradeRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'task_student_grades',
          fromJson: TaskStudentGrade.fromJson,
          toJson: (grade) => grade.toJson(),
          idSelector: (grade) => grade.id,
          robleService: robleService,
        );

  Future<TaskStudentGrade> createStudentGrade(
    TaskStudentGrade grade, {
    required String accessToken,
  }) {
    return create(grade, accessToken: accessToken);
  }

  Future<TaskStudentGrade?> getStudentGradeById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<TaskStudentGrade>> listStudentGrades({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<TaskStudentGrade> updateStudentGrade(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteStudentGrade(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
