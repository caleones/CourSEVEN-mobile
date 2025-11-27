import '../../models/user.dart';
import '../../repositories/user_repository.dart';

class UpdateUserProfileUseCase {
  final UserRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateUserProfileUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<User> execute({
    required String userId,
    String? firstName,
    String? lastName,
    String? email,
    String? username,
  }) async {
    final token = await getAccessToken();

    final updates = <String, dynamic>{};
    if (firstName != null && firstName.trim().isNotEmpty) {
      updates['first_name'] = firstName.trim();
    }
    if (lastName != null && lastName.trim().isNotEmpty) {
      updates['last_name'] = lastName.trim();
    }
    if (email != null && email.trim().isNotEmpty) {
      if (!_isValidEmail(email)) {
        throw ArgumentError('Invalid email format');
      }
      updates['email'] = email.trim();
    }
    if (username != null && username.trim().isNotEmpty) {
      updates['username'] = username.trim();
    }

    if (updates.isEmpty) {
      throw ArgumentError('No updates provided');
    }

    return repository.updateUser(userId, updates, accessToken: token);
  }

  bool _isValidEmail(String email) {
    final regex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    return regex.hasMatch(email);
  }
}
