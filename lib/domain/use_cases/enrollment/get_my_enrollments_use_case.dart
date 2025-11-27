import '../../models/enrollment.dart';
import '../../repositories/enrollment_repository.dart';

class GetMyEnrollmentsUseCase {
  final EnrollmentRepository _enrollmentRepository;
  final Future<String> Function() getAccessToken;

  GetMyEnrollmentsUseCase({
    required EnrollmentRepository enrollmentRepository,
    required this.getAccessToken,
  }) : _enrollmentRepository = enrollmentRepository;

  Future<List<Enrollment>> call(String userId) async {
    final token = await getAccessToken();
    return _enrollmentRepository.getEnrollmentsByStudent(
      userId,
      accessToken: token,
    );
  }
}
