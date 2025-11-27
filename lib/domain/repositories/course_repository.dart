import '../../core/services/roble_service.dart';
import '../models/course.dart';
import 'roble_crud_repository.dart';

class CourseRepository extends RobleCrudRepository<Course> {
  CourseRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'courses',
          fromJson: Course.fromJson,
          toJson: (course) => course.toJson(),
          idSelector: (course) => course.id,
          robleService: robleService,
        );

  Future<Course> createCourse(
    Course course, {
    required String accessToken,
  }) {
    return create(course, accessToken: accessToken);
  }

  Future<Course?> getCourseById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<Course>> listCourses({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<Course> updateCourse(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<Course> updateCourseEntity(
    Course course, {
    required String accessToken,
  }) {
    return updateEntity(course, accessToken: accessToken);
  }

  Future<bool> deleteCourse(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }

  Future<Course?> getCourseByJoinCode(
    String joinCode, {
    required String accessToken,
  }) async {
    final courses = await list(
      accessToken: accessToken,
      filters: {'join_code': joinCode},
    );
    return courses.isEmpty ? null : courses.first;
  }
}
