import '../../models/user.dart';
import '../../repositories/user_repository.dart';

class GetUserByIdUseCase {
  final UserRepository repository;
  final Future<String> Function() getAccessToken;

  GetUserByIdUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<User?> execute({required String userId}) async {
    final token = await getAccessToken();
    return repository.getUserById(userId, accessToken: token);
  }
}
