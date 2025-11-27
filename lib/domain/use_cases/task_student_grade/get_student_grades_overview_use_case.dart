import '../../models/course.dart';
import '../../models/learning_space.dart';
import '../../models/task.dart';
import '../../models/task_student_grade.dart';
import '../../repositories/course_repository.dart';
import '../../repositories/learning_space_repository.dart';
import '../../repositories/task_repository.dart';
import '../../repositories/task_student_grade_repository.dart';

class GetStudentGradesOverviewUseCase {
  final TaskStudentGradeRepository gradeRepository;
  final TaskRepository taskRepository;
  final LearningSpaceRepository learningSpaceRepository;
  final CourseRepository courseRepository;
  final Future<String> Function() getAccessToken;

  GetStudentGradesOverviewUseCase({
    required this.gradeRepository,
    required this.taskRepository,
    required this.learningSpaceRepository,
    required this.courseRepository,
    required this.getAccessToken,
  });

  Future<StudentGradesOverview> execute({required String studentId}) async {
    if (studentId.isEmpty) {
      throw ArgumentError('studentId cannot be empty');
    }

    final token = await getAccessToken();
    final grades = await gradeRepository.listStudentGrades(
      accessToken: token,
      filters: {'student_id': studentId},
    );

    if (grades.isEmpty) {
      return StudentGradesOverview.empty();
    }

    final taskMap = await _buildTaskMap(grades, token);
    final learningSpaceMap = await _buildLearningSpaceMap(taskMap, token);
    final courseMap = await _buildCourseMap(learningSpaceMap, token);

    final snapshots = <StudentGradeSnapshot>[];
    for (final grade in grades) {
      final task = taskMap[grade.taskId];
      final learningSpace =
          task != null ? learningSpaceMap[task.learningSpaceId] : null;
      final course =
          learningSpace != null ? courseMap[learningSpace.courseId] : null;
      snapshots.add(
        StudentGradeSnapshot(
          grade: grade,
          task: task,
          learningSpace: learningSpace,
          course: course,
        ),
      );
    }

    snapshots.sort(
      (a, b) => b.grade.calculatedAt.compareTo(a.grade.calculatedAt),
    );

    final averageFinal = _average(
      snapshots.map((snapshot) => snapshot.grade.finalGrade),
    );
    final averageTeacher = _average(
      snapshots.map((snapshot) => snapshot.grade.teacherComponent),
    );
    final averagePeer = _average(
      snapshots.map((snapshot) => snapshot.grade.peerComponent),
    );

    final top = _topPerformance(snapshots);
    final needsAttention = _lowestPerformance(snapshots);

    return StudentGradesOverview(
      snapshots: snapshots,
      averageFinalGrade: averageFinal,
      averageTeacherGrade: averageTeacher,
      averagePeerGrade: averagePeer,
      topPerformance: top,
      needsAttention: needsAttention,
    );
  }

  Future<Map<String, Task>> _buildTaskMap(
    List<TaskStudentGrade> grades,
    String token,
  ) async {
    final ids = grades.map((grade) => grade.taskId).toSet();
    final entries = <String, Task>{};
    for (final taskId in ids) {
      final task = await taskRepository.getTaskById(
        taskId,
        accessToken: token,
      );
      if (task != null) {
        entries[taskId] = task;
      }
    }
    return entries;
  }

  Future<Map<String, LearningSpace>> _buildLearningSpaceMap(
    Map<String, Task> taskMap,
    String token,
  ) async {
    final ids = taskMap.values.map((task) => task.learningSpaceId).toSet();
    final entries = <String, LearningSpace>{};
    for (final spaceId in ids) {
      final space = await learningSpaceRepository.getLearningSpaceById(
        spaceId,
        accessToken: token,
      );
      if (space != null) {
        entries[spaceId] = space;
      }
    }
    return entries;
  }

  Future<Map<String, Course>> _buildCourseMap(
    Map<String, LearningSpace> learningSpaceMap,
    String token,
  ) async {
    final ids = learningSpaceMap.values.map((space) => space.courseId).toSet();
    final entries = <String, Course>{};
    for (final courseId in ids) {
      final course = await courseRepository.getCourseById(
        courseId,
        accessToken: token,
      );
      if (course != null) {
        entries[courseId] = course;
      }
    }
    return entries;
  }

  static StudentGradeSnapshot? _topPerformance(
    List<StudentGradeSnapshot> snapshots,
  ) {
    if (snapshots.isEmpty) return null;
    StudentGradeSnapshot top = snapshots.first;
    for (final snapshot in snapshots.skip(1)) {
      if (snapshot.grade.finalGrade > top.grade.finalGrade) {
        top = snapshot;
      }
    }
    return top;
  }

  static StudentGradeSnapshot? _lowestPerformance(
    List<StudentGradeSnapshot> snapshots,
  ) {
    if (snapshots.isEmpty) return null;
    StudentGradeSnapshot low = snapshots.first;
    for (final snapshot in snapshots.skip(1)) {
      if (snapshot.grade.finalGrade < low.grade.finalGrade) {
        low = snapshot;
      }
    }
    return low;
  }

  double _average(Iterable<double> values) {
    var count = 0;
    var sum = 0.0;
    for (final value in values) {
      sum += value;
      count++;
    }
    if (count == 0) return 0;
    return sum / count;
  }
}

class StudentGradesOverview {
  final List<StudentGradeSnapshot> snapshots;
  final double averageFinalGrade;
  final double averageTeacherGrade;
  final double averagePeerGrade;
  final StudentGradeSnapshot? topPerformance;
  final StudentGradeSnapshot? needsAttention;

  const StudentGradesOverview({
    required this.snapshots,
    required this.averageFinalGrade,
    required this.averageTeacherGrade,
    required this.averagePeerGrade,
    this.topPerformance,
    this.needsAttention,
  });

  factory StudentGradesOverview.empty() {
    return const StudentGradesOverview(
      snapshots: [],
      averageFinalGrade: 0,
      averageTeacherGrade: 0,
      averagePeerGrade: 0,
      topPerformance: null,
      needsAttention: null,
    );
  }

  bool get hasGrades => snapshots.isNotEmpty;
  int get gradedTasksCount => snapshots.length;
}

class StudentGradeSnapshot {
  final TaskStudentGrade grade;
  final Task? task;
  final LearningSpace? learningSpace;
  final Course? course;

  const StudentGradeSnapshot({
    required this.grade,
    this.task,
    this.learningSpace,
    this.course,
  });

  String get taskTitle => task?.title ?? 'Tarea sin título';
  String get learningSpaceName => learningSpace?.name ?? 'Espacio sin nombre';
  String get courseName => course?.name ?? 'Curso sin nombre';
}
