import '../../repositories/learning_space_repository.dart';

class AutoRecalculateLearningSpaceWeightsUseCase {
  final LearningSpaceRepository repository;
  final Future<String> Function() getAccessToken;

  AutoRecalculateLearningSpaceWeightsUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<void> execute({required String courseId}) async {
    final token = await getAccessToken();
    if (token.isEmpty) {
      throw Exception('Sesión inválida.');
    }

    final spaces = await repository.listLearningSpaces(
      accessToken: token,
      filters: {'course_id': courseId},
    );

    if (spaces.isEmpty) {
      return;
    }

    spaces.sort((a, b) => a.position.compareTo(b.position));

    final divisions = spaces.length;
    final rawShare = 100 / divisions;
    final roundedShare = double.parse(rawShare.toStringAsFixed(2));
    var accumulated = 0.0;

    final weightAssignments = <_WeightAssignment>[];
    for (var i = 0; i < spaces.length; i++) {
      final isLast = i == spaces.length - 1;
      final value = isLast
          ? double.parse((100 - accumulated).toStringAsFixed(2))
          : roundedShare;
      accumulated += value;
      weightAssignments
          .add(_WeightAssignment(spaceId: spaces[i].id, weight: value));
    }

    await Future.wait(weightAssignments.map(
      (assignment) => repository.updateLearningSpace(
        assignment.spaceId,
        {'weight': assignment.weight},
        accessToken: token,
      ),
    ));
  }
}

class _WeightAssignment {
  final String spaceId;
  final double weight;

  _WeightAssignment({required this.spaceId, required this.weight});
}
