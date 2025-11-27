import '../../models/user.dart';
import '../../repositories/user_repository.dart';

class GetUserByEmailUseCase {
  final UserRepository repository;
  final Future<String> Function() getAccessToken;

  GetUserByEmailUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<User?> execute({required String email}) async {
    final token = await getAccessToken();
    return repository.getUserByEmail(email, accessToken: token);
  }
}
