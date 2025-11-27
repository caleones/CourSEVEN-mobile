import '../../models/task_submission.dart';
import '../../repositories/task_repository.dart';
import '../../repositories/task_submission_repository.dart';
import '../task_peer_review/calculate_peer_score_use_case.dart';

class CalculateFinalGradeUseCase {
  final TaskRepository taskRepository;
  final TaskSubmissionRepository submissionRepository;
  final CalculatePeerScoreUseCase calculatePeerScore;
  final Future<String> Function() getAccessToken;

  CalculateFinalGradeUseCase({
    required this.taskRepository,
    required this.submissionRepository,
    required this.calculatePeerScore,
    required this.getAccessToken,
  });

  Future<FinalGradeResult> execute({
    required String taskId,
    required String studentId,
    String? groupId,
    double? professorGrade,
  }) async {
    final token = await getAccessToken();

    final task = await taskRepository.getTaskById(taskId, accessToken: token);
    if (task == null) {
      throw ArgumentError('Task not found');
    }

    TaskSubmission? submission;

    if (groupId != null && groupId.isNotEmpty) {
      final groupSubmissions = await submissionRepository.list(
        accessToken: token,
        filters: {
          'task_id': taskId,
          'group_id': groupId,
        },
      );
      if (groupSubmissions.isNotEmpty) {
        submission = groupSubmissions.first;
      }
    }

    if (submission == null) {
      final submissions = await submissionRepository.list(
        accessToken: token,
        filters: {
          'task_id': taskId,
          'student_id': studentId,
        },
      );

      if (submissions.isEmpty) {
        throw ArgumentError('No submission found for this student');
      }
      submission = submissions.first;
    }

    double peerScore = 0.0;
    if (task.peerRatio > 0) {
      peerScore = await calculatePeerScore.execute(
        submissionId: submission.id,
      );
    }

    final profGrade = professorGrade ?? submission.teacherGrade ?? 0.0;

    final profWeight = task.teacherRatio / 100.0;
    final peerWeight = task.peerRatio / 100.0;

    final finalGrade = (profGrade * profWeight) + (peerScore * peerWeight);

    return FinalGradeResult(
      taskId: taskId,
      studentId: studentId,
      submissionId: submission.id,
      professorGrade: profGrade,
      peerScore: peerScore,
      finalGrade: finalGrade,
      professorRatio: task.teacherRatio,
      peerRatio: task.peerRatio,
    );
  }
}

class FinalGradeResult {
  final String taskId;
  final String studentId;
  final String submissionId;
  final double professorGrade;
  final double peerScore;
  final double finalGrade;
  final double professorRatio;
  final double peerRatio;

  const FinalGradeResult({
    required this.taskId,
    required this.studentId,
    required this.submissionId,
    required this.professorGrade,
    required this.peerScore,
    required this.finalGrade,
    required this.professorRatio,
    required this.peerRatio,
  });
}
