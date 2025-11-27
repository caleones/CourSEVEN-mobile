import '../../core/services/roble_service.dart';
import '../models/task.dart';
import 'roble_crud_repository.dart';

class TaskRepository extends RobleCrudRepository<Task> {
  TaskRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'tasks',
          fromJson: Task.fromJson,
          toJson: (task) => task.toJson(),
          idSelector: (task) => task.id,
          robleService: robleService,
        );

  Future<Task> createTask(
    Task task, {
    required String accessToken,
  }) {
    return create(task, accessToken: accessToken);
  }

  Future<Task?> getTaskById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<Task>> listTasks({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<Task> updateTask(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteTask(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
