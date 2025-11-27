import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/repositories/course_repository.dart';
import '../../../domain/repositories/enrollment_repository.dart';
import '../../../domain/repositories/user_repository.dart';
import '../../../domain/repositories/learning_space_repository.dart';
import '../../../domain/repositories/lesson_repository.dart';
import '../../../domain/repositories/content_block_repository.dart';
import '../../../domain/repositories/task_repository.dart';
import '../../../domain/repositories/task_submission_repository.dart';
import '../../../domain/repositories/task_peer_review_repository.dart';
import '../../../domain/repositories/task_student_grade_repository.dart';
import '../../../domain/repositories/learning_space_group_repository.dart';
import '../../../domain/repositories/learning_space_group_membership_repository.dart';

final courseRepositoryProvider =
    Provider<CourseRepository>((ref) => CourseRepository());

final enrollmentRepositoryProvider =
    Provider<EnrollmentRepository>((ref) => EnrollmentRepository());

final userRepositoryProvider =
    Provider<UserRepository>((ref) => UserRepository());

final learningSpaceRepositoryProvider =
    Provider<LearningSpaceRepository>((ref) => LearningSpaceRepository());

final lessonRepositoryProvider =
    Provider<LessonRepository>((ref) => LessonRepository());

final contentBlockRepositoryProvider =
    Provider<ContentBlockRepository>((ref) => ContentBlockRepository());

final taskRepositoryProvider =
    Provider<TaskRepository>((ref) => TaskRepository());

final taskSubmissionRepositoryProvider =
    Provider<TaskSubmissionRepository>((ref) => TaskSubmissionRepository());

final taskPeerReviewRepositoryProvider =
    Provider<TaskPeerReviewRepository>((ref) => TaskPeerReviewRepository());

final taskStudentGradeRepositoryProvider =
    Provider<TaskStudentGradeRepository>((ref) => TaskStudentGradeRepository());

final learningSpaceGroupRepositoryProvider =
    Provider<LearningSpaceGroupRepository>(
        (ref) => LearningSpaceGroupRepository());

final learningSpaceGroupMembershipRepositoryProvider =
    Provider<LearningSpaceGroupMembershipRepository>(
        (ref) => LearningSpaceGroupMembershipRepository());
