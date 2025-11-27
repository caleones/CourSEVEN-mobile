import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';

const Map<String, Map<int, String>> rubricCriteria = {
  'task_understanding': {
    2: 'Comprendió poco la consigna; gran parte del trabajo no responde al propósito de la tarea.',
    3: 'Comprendió parcialmente la consigna; responde a lo central, pero deja partes importantes sin desarrollar.',
    4: 'Comprendió bien la consigna y respondió de forma adecuada a casi todos los puntos de la tarea.',
    5: 'Comprendió profundamente la consigna; cumple y en algunos aspectos amplía el propósito conectando con lo visto en clase u otras fuentes.',
  },
  'content_quality': {
    2: 'El contenido es superficial o tiene errores importantes para el nivel; se usan poco las estrategias trabajadas en clase.',
    3: 'El contenido es correcto en lo básico, pero con errores, lagunas o poca profundidad en varios puntos.',
    4: 'El contenido es mayormente correcto, bien desarrollado y ajustado a las exigencias del grado.',
    5: 'El contenido es riguroso, profundo y bien justificado; integra conceptos, ejemplos y relaciones avanzadas para el nivel.',
  },
  'responsibility': {
    2: 'Incumplió plazos o acuerdos con frecuencia, tanto en clase como en la plataforma; otros tuvieron que esperar o rehacer trabajo.',
    3: 'Cumplió solo parte de lo acordado o entregó tarde en varias ocasiones, afectando el ritmo de la tarea.',
    4: 'Cumplió casi siempre con tiempos y acuerdos; cuando tuvo dificultades, avisó y buscó soluciones.',
    5: 'Cumplió siempre y, cuando fue posible, se anticipó; ayudó a organizar tareas y a recordar compromisos al grupo.',
  },
  'collaboration': {
    2: 'Trabajó de forma aislada o generó conflictos; escuchó poco y aceptó difícilmente las ideas de otros cuando la tarea requería colaboración.',
    3: 'Colaboró de forma irregular; a veces escuchó y ayudó, pero también hubo momentos de poca apertura o de imponer sus ideas.',
    4: 'Colaboró bien, escuchó, dialogó y respetó acuerdos en las actividades grupales y al apoyar a otros en tareas individuales.',
    5: 'Fue un ejemplo de colaboración; integró ideas, apoyó a compañeros, cuidó el clima del grupo y promovió que todos participaran.',
  },
  'self_regulation': {
    2: 'Se desorganiza con facilidad; suele dejar el trabajo para último momento y necesita recordatorios constantes para avanzar.',
    3: 'Se organiza a ratos, pero deja tareas incompletas o para el final; pierde el hilo entre sesiones presenciales o virtuales.',
    4: 'Planifica su trabajo, distribuye el tiempo y mantiene el foco la mayor parte del tiempo, tanto en clase como en casa.',
    5: 'Se organiza muy bien; anticipa lo que necesita, ajusta su plan cuando hay cambios y aprovecha la retroalimentación para mejorar.',
  },
  'communication': {
    2: 'Sus explicaciones, textos o productos son confusos; cuesta entender sus ideas tanto en persona como en la plataforma.',
    3: 'Comunica ideas básicas, pero con desorden, omisiones o poca claridad en algunos momentos.',
    4: 'Comunica sus ideas con claridad y estructura, ya sea oralmente, por escrito o mediante recursos digitales.',
    5: 'Explica de forma clara, ordenada y atractiva; adapta su comunicación al público y al formato de la tarea.',
  },
  'citizenship': {
    2: 'Ha mostrado actitudes injustas o irrespetuosas; no cuida el lenguaje ni las normas acordadas en clase o en línea.',
    3: 'En general respeta a los demás, pero a veces toma decisiones o hace comentarios poco justos o poco empáticos.',
    4: 'Respeta a todos, escucha y busca soluciones justas cuando hay desacuerdos; cuida las normas del grupo y del aula virtual.',
    5: 'Promueve activamente la justicia, el respeto y la honestidad; ayuda a resolver conflictos y a que nadie quede excluido.',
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
    return const PeerReviewRubric(
      criteria: [
        PeerReviewCriterionScore(
          id: 'task_understanding',
          label: 'Comprensión y logro de la tarea',
          weight: 0.18,
          description: 'Qué tanto entendió y cumplió el propósito de la tarea.',
          longDescription:
              'Evalúa si la persona leyó y usó adecuadamente las consignas, conectó la tarea con lo trabajado en clase y logró el propósito principal, tanto en trabajos individuales como grupales, presenciales o en línea.',
          score: 0,
        ),
        PeerReviewCriterionScore(
          id: 'content_quality',
          label: 'Calidad académica del trabajo',
          weight: 0.18,
          description: 'Rigor, corrección y profundidad del contenido.',
          longDescription:
              'Considera si el trabajo presenta ideas correctas para el nivel, bien fundamentadas, con ejemplos, procedimientos o evidencias claros, ya sea en ejercicios, proyectos, presentaciones u otros productos.',
          score: 0,
        ),
        PeerReviewCriterionScore(
          id: 'responsibility',
          label: 'Responsabilidad y cumplimiento',
          weight: 0.16,
          description: 'Cumplimiento de tiempos y acuerdos.',
          longDescription:
              'Evalúa si cumplió con plazos y acuerdos establecidos, tanto en clase como en la plataforma, si asumió sus compromisos y si avisó a tiempo cuando tuvo dificultades que afectaban el trabajo.',
          score: 0,
        ),
        PeerReviewCriterionScore(
          id: 'collaboration',
          label: 'Colaboración y trabajo en equipo',
          weight: 0.16,
          description: 'Cómo se relaciona y coopera con sus compañeros.',
          longDescription:
              'Considera cómo participa en tareas grupales o al apoyar a otros en tareas individuales: escucha, respeta decisiones, ayuda a organizar, comparte información y contribuye a un ambiente de trabajo respetuoso en aula y entornos digitales.',
          score: 0,
        ),
        PeerReviewCriterionScore(
          id: 'self_regulation',
          label: 'Autogestión y esfuerzo',
          weight: 0.12,
          description: 'Gestión del tiempo, constancia y organización personal.',
          longDescription:
              'Evalúa si planifica su trabajo, distribuye el tiempo, se mantiene concentrado, revisa lo que hace y ajusta su estrategia cuando recibe retroalimentación, tanto en tareas de clase como en trabajo autónomo.',
          score: 0,
        ),
        PeerReviewCriterionScore(
          id: 'communication',
          label: 'Comunicación y presentación',
          weight: 0.10,
          description: 'Claridad al expresar ideas y presentar el trabajo.',
          longDescription:
              'Considera si explica con claridad lo que hizo, si organiza bien sus textos, exposiciones o recursos digitales y si usa un lenguaje adecuado al contexto y al público, en formatos presenciales o en línea.',
          score: 0,
        ),
        PeerReviewCriterionScore(
          id: 'citizenship',
          label: 'Ciudadanía y convivencia',
          weight: 0.10,
          description: 'Respeto, justicia y cuidado del grupo al trabajar y evaluar.',
          longDescription:
              'Evalúa si trata con respeto a todas las personas, evita favoritismos y castigos injustos, cuida el lenguaje en clase y en la plataforma, y contribuye a resolver desacuerdos de manera dialogada y responsable.',
          score: 0,
        ),
      ],
    );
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
