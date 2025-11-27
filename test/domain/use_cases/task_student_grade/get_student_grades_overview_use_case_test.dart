import 'package:flutter_test/flutter_test.dart';

import 'package:courseven/domain/models/course.dart';
import 'package:courseven/domain/models/learning_space.dart';
import 'package:courseven/domain/models/task.dart';
import 'package:courseven/domain/models/task_student_grade.dart';
import 'package:courseven/domain/repositories/course_repository.dart';
import 'package:courseven/domain/repositories/learning_space_repository.dart';
import 'package:courseven/domain/repositories/task_repository.dart';
import 'package:courseven/domain/repositories/task_student_grade_repository.dart';
import 'package:courseven/domain/use_cases/task_student_grade/get_student_grades_overview_use_case.dart';

void main() {
  group('GetStudentGradesOverviewUseCase', () {
    test('throws when studentId is empty', () {
      final useCase = _buildUseCase();

      expect(
        () => useCase.execute(studentId: ''),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('returns empty overview when no grades exist', () async {
      final useCase = _buildUseCase();

      final result = await useCase.execute(studentId: 'student-1');

      expect(result.snapshots, isEmpty);
      expect(result.hasGrades, isFalse);
      expect(result.averageFinalGrade, 0);
      expect(result.topPerformance, isNull);
      expect(result.needsAttention, isNull);
    });

    test('aggregates grades, averages and relationships', () async {
      final now = DateTime(2024, 1, 10);
      final earlier = now.subtract(const Duration(days: 3));
      final grades = [
        TaskStudentGrade(
          id: 'grade-1',
          taskId: 'task-1',
          studentId: 'student-1',
          submissionId: 'submission-1',
          teacherComponent: 40,
          peerComponent: 10,
          finalGrade: 50,
          calculatedAt: now,
        ),
        TaskStudentGrade(
          id: 'grade-2',
          taskId: 'task-2',
          studentId: 'student-1',
          submissionId: 'submission-2',
          teacherComponent: 30,
          peerComponent: 15,
          finalGrade: 45,
          calculatedAt: earlier,
        ),
      ];

      final useCase = _buildUseCase(
        grades: grades,
        tasks: {
          'task-1': Task(
            id: 'task-1',
            learningSpaceId: 'space-1',
            title: 'Prototype Demo',
            position: 1,
            type: TaskType.group,
            weight: 20,
            teacherRatio: 70,
            peerRatio: 30,
            createdBy: 'teacher-1',
            createdAt: DateTime(2024, 1, 1),
            isActive: true,
          ),
          'task-2': Task(
            id: 'task-2',
            learningSpaceId: 'space-2',
            title: 'Pitch Deck',
            position: 2,
            type: TaskType.individual,
            weight: 30,
            teacherRatio: 100,
            peerRatio: 0,
            createdBy: 'teacher-1',
            createdAt: DateTime(2024, 1, 2),
            isActive: true,
          ),
        },
        spaces: {
          'space-1': LearningSpace(
            id: 'space-1',
            courseId: 'course-1',
            name: 'Ideación',
            position: 1,
            weight: 40,
            createdAt: DateTime(2023, 12, 1),
            lessonsCount: 0,
            tasksCount: 0,
          ),
          'space-2': LearningSpace(
            id: 'space-2',
            courseId: 'course-1',
            name: 'Ejecución',
            position: 2,
            weight: 60,
            createdAt: DateTime(2023, 12, 5),
            lessonsCount: 0,
            tasksCount: 0,
          ),
        },
        courses: {
          'course-1': Course(
            id: 'course-1',
            name: 'Innovation Lab',
            description: 'By Projects',
            joinCode: 'JOINME',
            teacherId: 'teacher-1',
            createdAt: DateTime(2023, 11, 2),
            isActive: true,
          ),
        },
      );

      final result = await useCase.execute(studentId: 'student-1');

      expect(result.hasGrades, isTrue);
      expect(result.snapshots, hasLength(2));
      expect(result.snapshots.first.grade.id, 'grade-1');
      expect(result.snapshots.last.grade.id, 'grade-2');
      expect(result.averageFinalGrade, closeTo(47.5, 0.0001));
      expect(result.averageTeacherGrade, closeTo(35, 0.0001));
      expect(result.averagePeerGrade, closeTo(12.5, 0.0001));
      expect(result.topPerformance?.grade.id, 'grade-1');
      expect(result.needsAttention?.grade.id, 'grade-2');
      expect(result.snapshots.first.task?.title, 'Prototype Demo');
      expect(result.snapshots.first.learningSpace?.name, 'Ideación');
      expect(result.snapshots.first.course?.name, 'Innovation Lab');
    });
  });
}

GetStudentGradesOverviewUseCase _buildUseCase({
  List<TaskStudentGrade> grades = const [],
  Map<String, Task> tasks = const {},
  Map<String, LearningSpace> spaces = const {},
  Map<String, Course> courses = const {},
}) {
  return GetStudentGradesOverviewUseCase(
    gradeRepository: _FakeTaskStudentGradeRepository(grades),
    taskRepository: _FakeTaskRepository(tasks),
    learningSpaceRepository: _FakeLearningSpaceRepository(spaces),
    courseRepository: _FakeCourseRepository(courses),
    getAccessToken: () async => 'token',
  );
}

class _FakeTaskStudentGradeRepository extends TaskStudentGradeRepository {
  _FakeTaskStudentGradeRepository(this._grades) : super(robleService: null);

  final List<TaskStudentGrade> _grades;

  @override
  Future<List<TaskStudentGrade>> listStudentGrades({
    required String accessToken,
    Map<String, String>? filters,
  }) async {
    final studentId = filters?['student_id'];
    if (studentId == null) {
      return List<TaskStudentGrade>.from(_grades);
    }
    return _grades
        .where((grade) => grade.studentId == studentId)
        .toList(growable: false);
  }
}

class _FakeTaskRepository extends TaskRepository {
  _FakeTaskRepository(this._tasks) : super(robleService: null);

  final Map<String, Task> _tasks;

  @override
  Future<Task?> getTaskById(
    String id, {
    required String accessToken,
  }) async {
    return _tasks[id];
  }
}

class _FakeLearningSpaceRepository extends LearningSpaceRepository {
  _FakeLearningSpaceRepository(this._spaces) : super(robleService: null);

  final Map<String, LearningSpace> _spaces;

  @override
  Future<LearningSpace?> getLearningSpaceById(
    String id, {
    required String accessToken,
  }) async {
    return _spaces[id];
  }
}

class _FakeCourseRepository extends CourseRepository {
  _FakeCourseRepository(this._courses) : super(robleService: null);

  final Map<String, Course> _courses;

  @override
  Future<Course?> getCourseById(
    String id, {
    required String accessToken,
  }) async {
    return _courses[id];
  }
}
