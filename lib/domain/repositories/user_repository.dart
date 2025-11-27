import '../../core/services/roble_service.dart';
import '../models/user.dart';
import 'roble_crud_repository.dart';

User _userFromJson(JsonMap json) {
  return User(
    id: json['_id'] as String,
    email: json['email'] as String,
    firstName: json['first_name'] as String,
    lastName: json['last_name'] as String,
    username: json['username'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
    isActive: (json['is_active'] as bool?) ?? true,
  );
}

JsonMap _userToJson(User user) {
  return {
    '_id': user.id,
    'email': user.email,
    'first_name': user.firstName,
    'last_name': user.lastName,
    'username': user.username,
    'created_at': user.createdAt.toIso8601String(),
    'is_active': user.isActive,
  };
}

class UserRepository extends RobleCrudRepository<User> {
  UserRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'users',
          fromJson: _userFromJson,
          toJson: _userToJson,
          idSelector: (user) => user.id,
          robleService: robleService,
        );

  Future<User> createUser(
    User user, {
    required String accessToken,
  }) {
    return create(user, accessToken: accessToken);
  }

  Future<User?> getUserById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<User?> getUserByEmail(
    String email, {
    required String accessToken,
  }) async {
    final users = await list(
      accessToken: accessToken,
      filters: {'email': email},
    );
    return users.isEmpty ? null : users.first;
  }

  Future<User?> getUserByUsername(
    String username, {
    required String accessToken,
  }) async {
    final users = await list(
      accessToken: accessToken,
      filters: {'username': username},
    );
    return users.isEmpty ? null : users.first;
  }

  Future<List<User>> listUsers({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<User> updateUser(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteUser(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
