import '../../core/services/roble_service.dart';
import '../models/task_submission.dart';
import 'roble_crud_repository.dart';

class TaskSubmissionRepository extends RobleCrudRepository<TaskSubmission> {
  TaskSubmissionRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'task_submissions',
          fromJson: TaskSubmission.fromJson,
          toJson: (submission) {
            final json = submission.toJson();
            final isGroupSubmission =
                (submission.groupId != null && submission.groupId!.isNotEmpty);
            if (!isGroupSubmission) {
              json.remove('is_editing');
              json.remove('who_is_editing');
            }
            return json;
          },
          idSelector: (submission) => submission.id,
          robleService: robleService,
        );

  Future<TaskSubmission> createSubmission(
    TaskSubmission submission, {
    required String accessToken,
  }) {
    return create(submission, accessToken: accessToken);
  }

  Future<TaskSubmission?> getSubmissionById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<TaskSubmission>> listSubmissions({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<TaskSubmission> updateSubmission(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteSubmission(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
