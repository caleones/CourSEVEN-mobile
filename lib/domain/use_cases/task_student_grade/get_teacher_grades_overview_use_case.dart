import '../../models/course.dart';
import '../../models/learning_space.dart';
import '../../models/task.dart';
import '../../models/task_student_grade.dart';
import '../../repositories/course_repository.dart';
import '../../repositories/learning_space_repository.dart';
import '../../repositories/task_repository.dart';
import '../../repositories/task_student_grade_repository.dart';

class TaskGradeAggregates {
  final Task task;

  final LearningSpace? learningSpace;

  final Course? course;

  final double averageFinalGrade;

  final double averageTeacherGrade;

  final double averagePeerGrade;

  const TaskGradeAggregates({
    required this.task,
    this.learningSpace,
    this.course,
    required this.averageFinalGrade,
    required this.averageTeacherGrade,
    required this.averagePeerGrade,
  });
}

class TeacherGradesOverview {
  final List<TaskGradeAggregates> aggregates;
  final double averageFinalGrade;
  final double averageTeacherGrade;
  final double averagePeerGrade;
  final TaskGradeAggregates? topPerformance;
  final TaskGradeAggregates? needsAttention;

  const TeacherGradesOverview({
    required this.aggregates,
    required this.averageFinalGrade,
    required this.averageTeacherGrade,
    required this.averagePeerGrade,
    this.topPerformance,
    this.needsAttention,
  });

  factory TeacherGradesOverview.empty() {
    return const TeacherGradesOverview(
      aggregates: [],
      averageFinalGrade: 0,
      averageTeacherGrade: 0,
      averagePeerGrade: 0,
      topPerformance: null,
      needsAttention: null,
    );
  }

  bool get hasGrades => aggregates.isNotEmpty;
  int get gradedTasksCount => aggregates.length;
}

class GetTeacherGradesOverviewUseCase {
  final TaskStudentGradeRepository gradeRepository;
  final TaskRepository taskRepository;
  final LearningSpaceRepository learningSpaceRepository;
  final CourseRepository courseRepository;
  final Future<String> Function() getAccessToken;

  GetTeacherGradesOverviewUseCase({
    required this.gradeRepository,
    required this.taskRepository,
    required this.learningSpaceRepository,
    required this.courseRepository,
    required this.getAccessToken,
  });

  Future<TeacherGradesOverview> execute({required String teacherId}) async {
    if (teacherId.isEmpty) {
      throw ArgumentError('teacherId cannot be empty');
    }
    final token = await getAccessToken();

    final courses = await courseRepository.listCourses(
      accessToken: token,
      filters: {'teacher_id': teacherId},
    );
    if (courses.isEmpty) {
      return TeacherGradesOverview.empty();
    }

    final Map<String, Course> courseMap = {
      for (final c in courses) c.id: c,
    };

    final List<Task> tasks = [];
    final Map<String, LearningSpace> learningSpaceMap = {};
    for (final course in courses) {
      final spaces = await learningSpaceRepository.listLearningSpaces(
        accessToken: token,
        filters: {'course_id': course.id},
      );
      for (final space in spaces) {
        learningSpaceMap[space.id] = space;
        final spaceTasks = await taskRepository.listTasks(
          accessToken: token,
          filters: {'learning_space_id': space.id},
        );

        tasks.addAll(spaceTasks.where((t) => t.createdBy == teacherId));
      }
    }

    if (tasks.isEmpty) {
      return TeacherGradesOverview.empty();
    }

    final List<TaskGradeAggregates> aggregates = [];
    double totalFinalSum = 0;
    double totalTeacherSum = 0;
    double totalPeerSum = 0;
    int totalGradeCount = 0;

    for (final task in tasks) {
      final grades = await gradeRepository.listStudentGrades(
        accessToken: token,
        filters: {'task_id': task.id},
      );
      if (grades.isEmpty) {
        continue;
      }
      double sumFinal = 0;
      double sumTeacher = 0;
      double sumPeer = 0;
      for (final grade in grades) {
        sumFinal += grade.finalGrade;
        sumTeacher += grade.teacherComponent;
        sumPeer += grade.peerComponent;
      }
      final count = grades.length;
      final avgFinal = sumFinal / count;
      final avgTeacher = sumTeacher / count;
      final avgPeer = sumPeer / count;

      totalFinalSum += sumFinal;
      totalTeacherSum += sumTeacher;
      totalPeerSum += sumPeer;
      totalGradeCount += count;

      final learningSpace = learningSpaceMap[task.learningSpaceId];
      final course = learningSpace != null ? courseMap[learningSpace.courseId] : null;
      aggregates.add(
        TaskGradeAggregates(
          task: task,
          learningSpace: learningSpace,
          course: course,
          averageFinalGrade: avgFinal,
          averageTeacherGrade: avgTeacher,
          averagePeerGrade: avgPeer,
        ),
      );
    }

    if (aggregates.isEmpty) {
      return TeacherGradesOverview.empty();
    }
    aggregates.sort((a, b) => b.task.createdAt.compareTo(a.task.createdAt));

    final overallAvgFinal = totalGradeCount > 0
        ? totalFinalSum / totalGradeCount
        : 0.0;
    final overallAvgTeacher = totalGradeCount > 0
        ? totalTeacherSum / totalGradeCount
        : 0.0;
    final overallAvgPeer = totalGradeCount > 0
        ? totalPeerSum / totalGradeCount
        : 0.0;

    TaskGradeAggregates? top;
    TaskGradeAggregates? low;
    for (final agg in aggregates) {
      if (top == null || agg.averageFinalGrade > top.averageFinalGrade) {
        top = agg;
      }
      if (low == null || agg.averageFinalGrade < low.averageFinalGrade) {
        low = agg;
      }
    }

    return TeacherGradesOverview(
      aggregates: aggregates,
      averageFinalGrade: overallAvgFinal,
      averageTeacherGrade: overallAvgTeacher,
      averagePeerGrade: overallAvgPeer,
      topPerformance: top,
      needsAttention: low,
    );
  }
}