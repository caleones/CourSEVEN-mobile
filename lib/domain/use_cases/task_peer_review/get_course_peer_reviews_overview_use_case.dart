import 'package:meta/meta.dart';
import 'dart:developer' as developer;

import '../../models/learning_space.dart';
import '../../models/task.dart';
import '../../models/task_peer_review.dart';
import '../../models/user.dart';
import '../../repositories/learning_space_repository.dart';
import '../../repositories/task_peer_review_repository.dart';
import '../../repositories/task_repository.dart';
import '../../repositories/user_repository.dart';

@immutable
class PeerReviewAggregate {
  final Task task;
  final LearningSpace? learningSpace;
  final TaskPeerReview review;
  final User reviewer;
  final User target;

  const PeerReviewAggregate({
    required this.task,
    required this.learningSpace,
    required this.review,
    required this.reviewer,
    required this.target,
  });
}

@immutable
class CoursePeerReviewsOverview {
  final List<PeerReviewAggregate> aggregates;

  const CoursePeerReviewsOverview(this.aggregates);

  bool get hasReviews => aggregates.isNotEmpty;
  int get totalReviews => aggregates.length;
}

class GetCoursePeerReviewsOverviewUseCase {
  final TaskRepository taskRepository;
  final TaskPeerReviewRepository peerReviewRepository;
  final LearningSpaceRepository learningSpaceRepository;
  final UserRepository userRepository;
  final Future<String?> Function() getAccessToken;

  const GetCoursePeerReviewsOverviewUseCase({
    required this.taskRepository,
    required this.peerReviewRepository,
    required this.learningSpaceRepository,
    required this.userRepository,
    required this.getAccessToken,
  });

  Future<CoursePeerReviewsOverview> execute({
    required String courseId,
  }) async {
    developer
        .log('GetCoursePeerReviewsOverviewUseCase.execute: courseId=$courseId');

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

    final List<PeerReviewAggregate> aggregates = [];
    final Map<String, User> userCache = {};

    for (final task in tasks) {
      final reviews = await peerReviewRepository.listPeerReviews(
        accessToken: token,
        filters: {'task_id': task.id},
      );

      for (final review in reviews) {
        User reviewer;
        if (userCache.containsKey(review.reviewerId)) {
          reviewer = userCache[review.reviewerId]!;
        } else {
          final u = await userRepository.getUserById(
            review.reviewerId,
            accessToken: token,
          );
          reviewer = u ?? _fallbackUser(review.reviewerId);
          userCache[review.reviewerId] = reviewer;
        }

        User target;
        if (userCache.containsKey(review.targetStudentId)) {
          target = userCache[review.targetStudentId]!;
        } else {
          final u = await userRepository.getUserById(
            review.targetStudentId,
            accessToken: token,
          );
          target = u ?? _fallbackUser(review.targetStudentId);
          userCache[review.targetStudentId] = target;
        }

        aggregates.add(
          PeerReviewAggregate(
            task: task,
            learningSpace: spaceMap[task.learningSpaceId],
            review: review,
            reviewer: reviewer,
            target: target,
          ),
        );
      }
    }

    aggregates.sort(
      (a, b) => b.review.createdAt.compareTo(a.review.createdAt),
    );

    developer.log(
        'Aggregated ${aggregates.length} peer reviews for course $courseId');

    return CoursePeerReviewsOverview(aggregates);
  }

  User _fallbackUser(String id) {
    final now = DateTime.now();
    return User(
      id: id,
      email: '',
      firstName: id,
      lastName: '',
      username: id,
      createdAt: now,
      isActive: true,
    );
  }
}
