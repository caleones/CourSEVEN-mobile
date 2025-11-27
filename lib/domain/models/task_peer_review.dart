import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';

const Map<String, Map<int, String>> rubricCriteria = {
  'punctuality': {
    2: 'Llegó tarde o faltó a la mayoría de sesiones, afectando al equipo.',
    3: 'Llegó tarde con frecuencia o se ausentó en varias ocasiones.',
    4: 'Fue puntual casi siempre y asistió a la mayoría de sesiones.',
    5: 'Llegó puntualmente a todas las reuniones del equipo.',
  },
  'contributions': {
    2: 'Se mantuvo pasivo y casi no aportó ideas ni trabajo al equipo.',
    3: 'Participó de forma esporádica en discusiones o tareas compartidas.',
    4: 'Realizó varios aportes útiles, aunque podría ser más propositivo.',
    5: 'Sus aportes fueron constantes y enriquecieron el trabajo del equipo.',
  },
  'commitment': {
    2: 'Mostró poco compromiso con las tareas o roles asignados al equipo.',
    3: 'A veces bajó su compromiso y eso retrasó el avance del equipo.',
    4: 'Asumió responsabilidades la mayor parte del tiempo, podría aportar más.',
    5: 'Se mantuvo siempre comprometido con las tareas y roles del equipo.',
  },
  'attitude': {
    2: 'Mostró una actitud negativa o indiferente hacia el trabajo del equipo.',
    3: 'A veces tuvo buena actitud, pero no suficiente para impactar al equipo.',
    4: 'Generalmente mantuvo una actitud abierta y positiva que ayudó al equipo.',
    5: 'Siempre mostró actitud positiva y disposición para aportar con calidad.',
  },
};

String rubricLabel(String criterionKey, int score) {
  return rubricCriteria[criterionKey]?[score] ?? '';
}

@immutable
class TaskPeerReview {
  final String id;
  final String taskId;
  final String submissionId;
  final String reviewerId;
  final String targetStudentId;
  final PeerReviewRubric rubric;
  final double score;
  final DateTime createdAt;

  const TaskPeerReview({
    required this.id,
    required this.taskId,
    required this.submissionId,
    required this.reviewerId,
    required this.targetStudentId,
    required this.rubric,
    required this.score,
    required this.createdAt,
  });

  factory TaskPeerReview.fromJson(Map<String, dynamic> json) {
    final rubric = PeerReviewRubric.fromJson(json['rubric_scores']);
    return TaskPeerReview(
      id: json['_id'] as String,
      taskId: json['task_id'] as String,
      submissionId: json['submission_id'] as String,
      reviewerId: json['reviewer_id'] as String,
      targetStudentId: json['target_student_id'] as String,
      rubric: rubric,
      score: rubric.weightedScore,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    final normalizedScore = rubric.weightedScore;
    return {
      'task_id': taskId,
      'submission_id': submissionId,
      'reviewer_id': reviewerId,
      'target_student_id': targetStudentId,
      'rubric_scores': rubric.toJson(),
      'score': normalizedScore,
      'created_at': createdAt.toIso8601String(),
    };
  }

  double criterionValue(String criterionId) => rubric.criteria
      .firstWhere(
        (c) => c.id == criterionId,
        orElse: () => PeerReviewCriterionScore.empty(criterionId),
      )
      .score;

  TaskPeerReview copyWith({
    String? id,
    String? taskId,
    String? submissionId,
    String? reviewerId,
    String? targetStudentId,
    PeerReviewRubric? rubric,
    double? score,
    DateTime? createdAt,
  }) {
    return TaskPeerReview(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      submissionId: submissionId ?? this.submissionId,
      reviewerId: reviewerId ?? this.reviewerId,
      targetStudentId: targetStudentId ?? this.targetStudentId,
      rubric: rubric ?? this.rubric,
      score: score ?? this.score,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'TaskPeerReview{id: $id, taskId: $taskId, submissionId: $submissionId, reviewerId: $reviewerId, targetStudentId: $targetStudentId, score: $score}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is TaskPeerReview &&
        other.id == id &&
        other.taskId == taskId &&
        other.submissionId == submissionId &&
        other.reviewerId == reviewerId &&
        other.targetStudentId == targetStudentId &&
        other.rubric == rubric &&
        other.score == score &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        taskId.hashCode ^
        submissionId.hashCode ^
        reviewerId.hashCode ^
        targetStudentId.hashCode ^
        rubric.hashCode ^
        score.hashCode ^
        createdAt.hashCode;
  }
}

@immutable
class PeerReviewRubric {
  final List<PeerReviewCriterionScore> criteria;

  const PeerReviewRubric({required this.criteria});

  factory PeerReviewRubric.standard() {
    return const PeerReviewRubric(criteria: [
      PeerReviewCriterionScore(
        id: 'participation',
        label: 'Participación',
        weight: 0.4,
        description: 'Qué tanto participó en el trabajo del grupo.',
        longDescription:
            'Evalúa si tu compañero asistió, aportó ideas y trabajó activamente con el equipo.',
        score: 0,
      ),
      PeerReviewCriterionScore(
        id: 'collaboration',
        label: 'Trabajo en equipo',
        weight: 0.3,
        description: 'Qué tan bien colaboró con los demás.',
        longDescription:
            'Considera si apoyó a los demás, compartió información y mantuvo una actitud constructiva.',
        score: 0,
      ),
      PeerReviewCriterionScore(
        id: 'responsibility',
        label: 'Responsabilidad',
        weight: 0.3,
        description: 'Cumplió con los compromisos del equipo.',
        longDescription:
            'Evalúa si entregó a tiempo sus partes, estuvo disponible y cerró pendientes críticos.',
        score: 0,
      ),
    ]);
  }

  factory PeerReviewRubric.fromJson(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final rawCriteria = raw['criteria'];
      if (rawCriteria is List) {
        final parsed = rawCriteria
            .whereType<Map<String, dynamic>>()
            .map(PeerReviewCriterionScore.fromJson)
            .toList();
        return PeerReviewRubric(criteria: parsed);
      }
    }
    return const PeerReviewRubric(criteria: []);
  }

  Map<String, dynamic> toJson() => {
        'criteria': criteria.map((c) => c.toJson()).toList(),
      };

  double get weightedScore {
    if (criteria.isEmpty) return 0;
    final weightSum = criteria.fold<double>(0, (acc, c) => acc + c.weight);
    return criteria.fold<double>(0, (acc, c) {
          final normalizedWeight = weightSum <= 0
              ? 1 / criteria.length
              : (c.weight / weightSum).clamp(0, 1);
          return acc + normalizedWeight * c.normalizedScore;
        }) *
        PeerReviewCriterionScore.maxScore;
  }

  PeerReviewRubric applyScoreUpdates(Map<String, double> scores) {
    if (scores.isEmpty || criteria.isEmpty) return this;

    final updatedCriteria = criteria.map((criterion) {
      final update = scores[criterion.id];
      if (update == null) return criterion;

      final clamped = update.clamp(0, PeerReviewCriterionScore.maxScore);
      return criterion.copyWith(score: clamped.toDouble());
    }).toList();

    return copyWith(criteria: updatedCriteria);
  }

  PeerReviewRubric copyWith({List<PeerReviewCriterionScore>? criteria}) {
    return PeerReviewRubric(criteria: criteria ?? this.criteria);
  }
}

@immutable
class PeerReviewCriterionScore {
  static const double maxScore = 5;

  final String id;
  final String label;
  final double weight;
  final String description;
  final String longDescription;
  final double score;
  final String strengthsComment;
  final String improvementComment;

  const PeerReviewCriterionScore({
    required this.id,
    required this.label,
    required this.weight,
    required this.description,
    required this.longDescription,
    required this.score,
    this.strengthsComment = '',
    this.improvementComment = '',
  });

  factory PeerReviewCriterionScore.fromJson(Map<String, dynamic> json) {
    return PeerReviewCriterionScore(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      weight: (json['weight'] as num?)?.toDouble() ?? 0,
      description: json['description'] as String? ?? '',
      longDescription: json['long_description'] as String? ?? '',
      score: (json['score'] as num?)?.toDouble() ?? 0,
      strengthsComment: json['strengths_comment'] as String? ?? '',
      improvementComment: json['improvement_comment'] as String? ?? '',
    );
  }

  factory PeerReviewCriterionScore.empty(String id) => PeerReviewCriterionScore(
        id: id,
        label: '',
        weight: 0,
        description: '',
        longDescription: '',
        score: 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'weight': weight,
        'description': description,
        'long_description': longDescription,
        'score': score,
        'strengths_comment': strengthsComment,
        'improvement_comment': improvementComment,
      };

  double get normalizedScore => (score.clamp(0, maxScore)) / maxScore;

  PeerReviewCriterionScore copyWith({
    String? id,
    String? label,
    double? weight,
    String? description,
    String? longDescription,
    double? score,
    String? strengthsComment,
    String? improvementComment,
  }) {
    return PeerReviewCriterionScore(
      id: id ?? this.id,
      label: label ?? this.label,
      weight: weight ?? this.weight,
      description: description ?? this.description,
      longDescription: longDescription ?? this.longDescription,
      score: score ?? this.score,
      strengthsComment: strengthsComment ?? this.strengthsComment,
      improvementComment: improvementComment ?? this.improvementComment,
    );
  }

  bool get hasComments =>
      strengthsComment.trim().isNotEmpty ||
      improvementComment.trim().isNotEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PeerReviewCriterionScore &&
        other.id == id &&
        other.label == label &&
        other.weight == weight &&
        other.description == description &&
        other.longDescription == longDescription &&
        other.score == score &&
        other.strengthsComment == strengthsComment &&
        other.improvementComment == improvementComment;
  }

  @override
  int get hashCode => Object.hash(
        id,
        label,
        weight,
        description,
        longDescription,
        score,
        strengthsComment,
        improvementComment,
      );
}
