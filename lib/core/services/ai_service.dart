import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../../domain/models/task_peer_review.dart';
import '../../domain/models/peer_review_health_check_result.dart';

class AiService {
  static const String _defaultBaseUrl = 'https://api.deepseek.com';
  static const String _defaultModel = 'deepseek-chat';

  String? _apiKeyCache;

  String? _apiKey() {
    if (_apiKeyCache != null) {
      return _apiKeyCache;
    }
    try {
      if (dotenv.isInitialized) {
        _apiKeyCache = dotenv.maybeGet('DEEPSEEK_API_KEY');
      }
    } catch (_) {}
    return _apiKeyCache;
  }

  Future<PeerReviewHealthCheckResult> validatePeerReview({
    required PeerReviewRubric rubric,
    String? reviewerLabel,
    String? targetLabel,
    String? taskTitle,
  }) async {
    final apiKey = _apiKey();
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception(
        'Falta la clave de la API para DeepSeek. '
        'Asegúrate de definir DEEPSEEK_API_KEY en tu archivo .env.',
      );
    }

    final messages = _buildMessages(
      rubric: rubric,
      reviewerLabel: reviewerLabel,
      targetLabel: targetLabel,
      taskTitle: taskTitle,
    );

    final body = jsonEncode({
      'model': _defaultModel,
      'messages': messages,
      'temperature': 0.0,
    });

    final response = await http.post(
      Uri.parse('$_defaultBaseUrl/chat/completions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: body,
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Error al consultar el servicio de IA (código ${response.statusCode}).',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw Exception('La IA no devolvió una respuesta válida.');
    }

    final message = choices.first['message'] as Map<String, dynamic>? ?? {};
    final content = message['content']?.toString().trim() ?? '';

    final parts = content.split(RegExp(r'\s+'));
    bool isValid = false;
    if (parts.isNotEmpty) {
      final decision = parts.first.toLowerCase();
      if (decision.startsWith('sí') || decision.startsWith('si')) {
        isValid = true;
      } else if (decision.startsWith('no')) {
        isValid = false;
      }
    }
    final explanation = content
        .replaceFirst(
          RegExp(r'^(S[IÍ]|SI|NO)\s*[-:]\s*', caseSensitive: false),
          '',
        )
        .trim();

    return PeerReviewHealthCheckResult(
      isValid: isValid,
      message: explanation,
    );
  }

  List<Map<String, String>> _buildMessages({
    required PeerReviewRubric rubric,
    String? reviewerLabel,
    String? targetLabel,
    String? taskTitle,
  }) {
    final String header = [
      if (taskTitle != null && taskTitle.isNotEmpty) 'Tarea: $taskTitle',
      if (reviewerLabel != null && reviewerLabel.isNotEmpty)
        'Evaluador: $reviewerLabel',
      if (targetLabel != null && targetLabel.isNotEmpty)
        'Evaluado: $targetLabel',
    ].join('\n');

    final buffer = StringBuffer();
    if (header.isNotEmpty) {
      buffer.writeln(header);
      buffer.writeln();
    }

    buffer.writeln(
        'Evaluación: Aquí se presenta la rúbrica de coevaluación completa. Para cada criterio se detalla el peso, el puntaje asignado, el comentario de fortaleza y el comentario de oportunidad de mejora:');
    for (final criterion in rubric.criteria) {
      buffer.writeln('- Criterio: ${criterion.label}');
      buffer
          .writeln('  • Peso: ${(criterion.weight * 100).toStringAsFixed(0)}%');
      buffer.writeln(
          '  • Puntaje: ${criterion.score.toStringAsFixed(1)} / ${PeerReviewCriterionScore.maxScore.toStringAsFixed(1)}');
      final strengths = (criterion.strengthsComment ?? '').trim();
      final improvement = (criterion.improvementComment ?? '').trim();
      buffer.writeln(
          '  • Fortalezas: ${strengths.isEmpty ? "(sin comentario)" : strengths}');
      buffer.writeln(
          '  • Oportunidades de mejora: ${improvement.isEmpty ? "(sin comentario)" : improvement}');
      buffer.writeln();
    }

    const systemMessage =
        'Eres un asistente experto en moderar coevaluaciones entre pares en un contexto educativo. '
        'Tu tarea es decidir si la coevaluación mostrada es válida para ser enviada al docente. '
        'Una coevaluación válida debe ser respetuosa, coherente con los puntajes asignados, específica y útil para que el compañero pueda mejorar. '
        'Debes considerar si las notas y los comentarios son consistentes, si el lenguaje es constructivo y si evita insultos, burlas, ataques personales o comentarios pasivo-agresivos. '
        'Si detectas castigo injustificado, notas claramente infladas sin sustento, posibles intentos de humillar o ridiculizar al compañero, o comentarios vacíos que no aportan nada, debes marcarla como NO válida. '
        'En caso de duda seria, decide que NO es válida. '
        'Tu respuesta debe ser exactamente una de estas dos opciones: '
        '"SÍ - <breve explicación en una o dos frases>" o "NO - <breve explicación en una o dos frases>". '
        'No agregues más texto, ni instrucciones adicionales, ni repitas la rúbrica.';

    final userMessage = buffer.toString().trim();

    return [
      {'role': 'system', 'content': systemMessage},
      {'role': 'user', 'content': userMessage},
    ];
  }
}
