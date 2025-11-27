import 'package:meta/meta.dart';
import 'dart:developer' as developer;

import '../../models/learning_space.dart';
import '../../models/task.dart';
import '../../repositories/learning_space_repository.dart';
import '../../repositories/task_repository.dart';
import '../../repositories/task_submission_repository.dart';
import '../../repositories/task_student_grade_repository.dart';

@immutable
class SubmissionTaskOverview {
  final Task task;
  final LearningSpace? learningSpace;
  final int totalSubmissions;
  final int ungradedSubmissions;

  const SubmissionTaskOverview({
    required this.task,
    required this.learningSpace,
    required this.totalSubmissions,
    required this.ungradedSubmissions,
  });

  bool get needsGrading => ungradedSubmissions > 0;
}

@immutable
class CourseSubmissionsOverview {
  final List<SubmissionTaskOverview> tasks;

  const CourseSubmissionsOverview(this.tasks);

  int get pendingCount => tasks.where((t) => t.needsGrading).length;
  int get gradedCount => tasks.where((t) => !t.needsGrading).length;
  bool get hasTasks => tasks.isNotEmpty;
}

class GetCourseSubmissionsOverviewUseCase {
  final TaskRepository taskRepository;
  final TaskSubmissionRepository submissionRepository;
  final TaskStudentGradeRepository gradeRepository;
  final LearningSpaceRepository learningSpaceRepository;
  final Future<String?> Function() getAccessToken;

  const GetCourseSubmissionsOverviewUseCase({
    required this.taskRepository,
    required this.submissionRepository,
    required this.gradeRepository,
    required this.learningSpaceRepository,
    required this.getAccessToken,
  });

  Future<CourseSubmissionsOverview> execute({
    required String courseId,
  }) async {
    developer
        .log('GetCourseSubmissionsOverviewUseCase.execute: courseId=$courseId');

    final token = await getAccessToken() ?? '';

    final spaces = await learningSpaceRepository.listLearningSpaces(
      accessToken: token,
      filters: {'course_id': courseId},
    );

    final spaceMap = {for (final s in spaces) s.id: s};

    final List<Task> tasks = [];
    for (final space in spaces) {
      final spaceTasks = await taskRepository.listTasks(
        accessToken: token,
        filters: {'learning_space_id': space.id},
      );
      tasks.addAll(spaceTasks);
    }

    final List<SubmissionTaskOverview> aggregated = [];

    for (final task in tasks) {
      final submissions = await submissionRepository.listSubmissions(
        accessToken: token,
        filters: {'task_id': task.id},
      );

      final submitted = submissions
          .where((s) => s.submittedAt != null && s.isSubmitted)
          .toList();

      if (submitted.isEmpty) {
        continue;
      }

      int ungraded = 0;

      for (final submission in submitted) {
        final grades = await gradeRepository.listStudentGrades(
          accessToken: token,
          filters: {'submission_id': submission.id},
        );
        if (grades.isEmpty) {
          ungraded++;
        }
      }

      aggregated.add(
        SubmissionTaskOverview(
          task: task,
          learningSpace: spaceMap[task.learningSpaceId],
          totalSubmissions: submitted.length,
          ungradedSubmissions: ungraded,
        ),
      );
    }

    aggregated.sort(
      (a, b) => b.task.createdAt.compareTo(a.task.createdAt),
    );

    developer.log(
        'Aggregated ${aggregated.length} tasks with submissions for course $courseId');

    return CourseSubmissionsOverview(aggregated);
  }
}
