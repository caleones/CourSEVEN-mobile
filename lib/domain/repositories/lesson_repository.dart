import '../../core/services/roble_service.dart';
import '../models/lesson.dart';
import 'roble_crud_repository.dart';

class LessonRepository extends RobleCrudRepository<Lesson> {
  LessonRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'lessons',
          fromJson: Lesson.fromJson,
          toJson: (lesson) => lesson.toJson(),
          idSelector: (lesson) => lesson.id,
          robleService: robleService,
        );

  Future<Lesson> createLesson(
    Lesson lesson, {
    required String accessToken,
  }) {
    return create(lesson, accessToken: accessToken);
  }

  Future<Lesson?> getLessonById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<Lesson>> listLessons({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<Lesson> updateLesson(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteLesson(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
