// ignore_for_file: empty_catches

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/services/roble_service.dart';
import '../../../domain/models/user.dart';

class AuthState {
  final User? user;
  final bool isLoading;
  final String? error;
  final bool isInitialized;

  const AuthState({
    this.user,
    this.isLoading = false,
    this.error,
    this.isInitialized = false,
  });

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    User? user,
    bool? isLoading,
    String? error,
    bool? isInitialized,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final RobleService _robleService;
  static const _secureStorage = FlutterSecureStorage();

  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _keepLoggedInKey = 'keep_logged_in';
  static const String _userEmailKey = 'user_email';
  static const String _loginIdentifierKey = 'login_identifier';
  static const String _userPasswordKey = 'user_password';
  static const Duration _tokenValidationWindow = Duration(minutes: 2);

  String? _cachedAccessToken;
  DateTime? _lastTokenValidation;
  String? _volatileRefreshToken;

  AuthNotifier(this._robleService) : super(const AuthState()) {
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final keepLoggedInStr = await _secureStorage.read(key: _keepLoggedInKey);
      final keepLoggedIn = keepLoggedInStr == 'true';

      if (!keepLoggedIn) {
        state = state.copyWith(isInitialized: true);
        return;
      }

      final accessToken = await getAccessToken(forceValidation: true);
      if (accessToken != null) {
        final storedEmail = await _secureStorage.read(key: _userEmailKey);
        if (storedEmail != null && storedEmail.isNotEmpty) {
          final dbUser = await _robleService.getUserFromDatabase(
            accessToken: accessToken,
            email: storedEmail,
          );

          if (dbUser != null) {
            final user = User(
              id: dbUser['_id']?.toString() ?? '',
              email: dbUser['email']?.toString() ?? storedEmail,
              firstName: dbUser['first_name']?.toString() ?? '',
              lastName: dbUser['last_name']?.toString() ?? '',
              username: dbUser['username']?.toString() ?? '',
              createdAt: dbUser['created_at'] != null
                  ? DateTime.parse(dbUser['created_at'].toString())
                  : DateTime.now(),
            );

            state = state.copyWith(user: user, isInitialized: true);
            return;
          }
        }
      }

      final rescued = await _attemptReauthentication();
      if (!rescued) {
        await _clearSession();
      }

      state = state.copyWith(isInitialized: true);
    } catch (e) {
      await _clearSession();
      state = state.copyWith(isInitialized: true);
    }
  }

  Future<bool> login({
    required String identifier,
    required String password,
    bool keepLoggedIn = false,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final response = await _robleService.login(
        email: identifier.trim(),
        password: password,
      );

      if (response['success'] == true && response['data'] != null) {
        final userData = response['data'];
        final user = User(
          id: userData['_id']?.toString() ?? '',
          email: userData['email']?.toString() ?? '',
          firstName: userData['first_name']?.toString() ?? '',
          lastName: userData['last_name']?.toString() ?? '',
          username: userData['username']?.toString() ?? '',
          createdAt: userData['created_at'] != null
              ? DateTime.parse(userData['created_at'].toString())
              : DateTime.now(),
        );

        final accessToken = response['accessToken'] ?? response['access_token'];
        final refreshToken =
            response['refreshToken'] ?? response['refresh_token'];

        if (accessToken != null) {
          await _persistSessionTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            keepLoggedIn: keepLoggedIn,
            email: user.email,
            identifier: identifier.trim(),
            password: password,
          );
        }

        state = state.copyWith(user: user, isLoading: false);
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'Credenciales inválidas',
        );
        return false;
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error al iniciar sesión: $e',
      );
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String username,
    required String firstName,
    required String lastName,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await _robleService.signup(
        email: email.trim(),
        password: password,
        name: '$firstName $lastName'.trim(),
      );

      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error al registrar usuario: $e',
      );
      return false;
    }
  }

  Future<bool> resendVerificationCode({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    try {
      await _robleService.signup(
        email: email.trim(),
        password: password,
        name: '$firstName $lastName'.trim(),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> ensureUserProfileRecord({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String username,
  }) async {
    try {
      final authLogin = await _robleService.loginAuth(
        email: email.trim(),
        password: password,
      );
      final accessToken =
          (authLogin['accessToken'] ?? authLogin['access_token']) as String?;
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('No se obtuvo token para crear el usuario');
      }

      final normalizedEmail = email.trim().toLowerCase();
      final existingUser = await _robleService.getUserFromDatabase(
        accessToken: accessToken,
        email: normalizedEmail,
      );

      if (existingUser != null) {
        return true;
      }
      await _robleService.createUserInDatabase(
        accessToken: accessToken,
        email: normalizedEmail,
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        username: username.trim(),
      );
      return true;
    } catch (e) {
      final message = e.toString().toLowerCase();
      if (message.contains('duplicate') ||
          message.contains('ya existe') ||
          message.contains('already exists')) {
        return true;
      }
      return false;
    }
  }

  Future<bool> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    try {
      final response = await _robleService.verifyEmail(
        email: email.trim(),
        code: code.trim(),
      );
      return response['success'] == true || response.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> completePasswordReset({
    required String resetUrl,
    required String newPassword,
  }) async {
    try {
      final response = await _robleService.completePasswordReset(
        resetUrl: resetUrl.trim(),
        newPassword: newPassword,
      );
      return response['success'] == true || response.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  String? extractTokenFromResetUrl(String url) {
    return _robleService.extractTokenFromResetUrl(url.trim());
  }

  Future<bool> validateResetToken(String token) async {
    try {
      return await _robleService.validateResetToken(token);
    } catch (_) {
      return false;
    }
  }

  Future<bool> resetPasswordWithToken({
    required String token,
    required String newPassword,
  }) async {
    try {
      final response = await _robleService.resetPassword(
        token: token,
        newPassword: newPassword,
      );
      return response['success'] == true || response.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> checkEmailAvailable(String email) async {
    try {
      return await _robleService.isEmailAvailable(email);
    } catch (e) {
      return false;
    }
  }

  Future<bool> checkUsernameAvailable(String username) async {
    try {
      return await _robleService.isUsernameAvailable(username);
    } catch (e) {
      return false;
    }
  }

  Future<bool> requestPasswordReset(String email) async {
    try {
      final response =
          await _robleService.requestPasswordReset(email: email.trim());
      return response['success'] == true;
    } catch (e) {
      return false;
    }
  }

  Future<void> logout() async {
    await _clearSession();
    state = state.copyWith(clearUser: true, isLoading: false, clearError: true);
  }

  Future<String?> getAccessToken({bool forceValidation = false}) async {
    var token = await _readStoredAccessToken();
    if (token == null || token.isEmpty) {
      return await _refreshAccessToken();
    }

    final needsValidation = forceValidation ||
        _lastTokenValidation == null ||
        DateTime.now().difference(_lastTokenValidation!) >
            _tokenValidationWindow;

    if (!needsValidation) {
      return token;
    }

    final valid = await _isTokenValid(token);
    if (valid) {
      _lastTokenValidation = DateTime.now();
      return token;
    }

    return await _refreshAccessToken();
  }

  Future<bool> rescuePersistentSession() async {
    final keepLoggedInStr = await _secureStorage.read(key: _keepLoggedInKey);
    final wantsPersistentSession = keepLoggedInStr == 'true';
    if (!wantsPersistentSession) {
      return false;
    }

    final storedToken = await _readStoredAccessToken();
    if (storedToken != null && storedToken.isNotEmpty) {
      return true;
    }

    return await _attemptReauthentication();
  }

  Future<void> _clearSession() async {
    await _secureStorage.deleteAll();
    _cachedAccessToken = null;
    _lastTokenValidation = null;
    _volatileRefreshToken = null;
  }

  Future<void> _persistSessionTokens({
    required String accessToken,
    String? refreshToken,
    required bool keepLoggedIn,
    required String email,
    String? identifier,
    String? password,
  }) async {
    _cachedAccessToken = accessToken;
    _volatileRefreshToken = refreshToken ?? _volatileRefreshToken;
    _lastTokenValidation = DateTime.now();

    if (keepLoggedIn) {
      await _secureStorage.write(key: _accessTokenKey, value: accessToken);
      await _secureStorage.write(key: _userEmailKey, value: email);
      await _secureStorage.write(
        key: _keepLoggedInKey,
        value: 'true',
      );
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _secureStorage.write(key: _refreshTokenKey, value: refreshToken);
      }
      if (identifier != null &&
          identifier.isNotEmpty &&
          password != null &&
          password.isNotEmpty) {
        await _secureStorage.write(
            key: _loginIdentifierKey, value: identifier.trim());
        await _secureStorage.write(key: _userPasswordKey, value: password);
      }
    } else {
      await _secureStorage.write(key: _userEmailKey, value: email);
      await _secureStorage.write(key: _keepLoggedInKey, value: 'false');
      await _secureStorage.delete(key: _accessTokenKey);
      await _secureStorage.delete(key: _refreshTokenKey);
      await _secureStorage.delete(key: _loginIdentifierKey);
      await _secureStorage.delete(key: _userPasswordKey);
    }
  }

  Future<String?> _readStoredAccessToken() async {
    if (_cachedAccessToken != null && _cachedAccessToken!.isNotEmpty) {
      return _cachedAccessToken;
    }
    final stored = await _secureStorage.read(key: _accessTokenKey);
    _cachedAccessToken = stored;
    return stored;
  }

  Future<String?> _readStoredRefreshToken() async {
    if (_volatileRefreshToken != null && _volatileRefreshToken!.isNotEmpty) {
      return _volatileRefreshToken;
    }
    final stored = await _secureStorage.read(key: _refreshTokenKey);
    _volatileRefreshToken = stored;
    return stored;
  }

  Future<bool> _isTokenValid(String? token) async {
    if (token == null || token.isEmpty) return false;
    try {
      final tokenCheck = await _robleService.verifyToken(accessToken: token);
      return tokenCheck['valid'] == true || tokenCheck['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _refreshAccessToken() async {
    final refreshToken = await _readStoredRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _handleExpiredSession();
      return null;
    }
    try {
      final refreshed = await _robleService.refreshAccessToken(refreshToken);
      if (refreshed == null) {
        await _handleExpiredSession();
        return null;
      }
      final newAccessToken =
          refreshed['accessToken'] ?? refreshed['access_token'];
      final newRefreshToken = refreshed['refreshToken'] ??
          refreshed['refresh_token'] ??
          refreshToken;

      if (newAccessToken == null || newAccessToken.isEmpty) {
        await _handleExpiredSession();
        return null;
      }

      await _secureStorage.write(key: _accessTokenKey, value: newAccessToken);
      await _secureStorage.write(key: _refreshTokenKey, value: newRefreshToken);
      _cachedAccessToken = newAccessToken;
      _volatileRefreshToken = newRefreshToken;
      _lastTokenValidation = DateTime.now();
      return newAccessToken;
    } catch (e) {
      await _handleExpiredSession();
      return null;
    }
  }

  Future<void> _handleExpiredSession() async {
    final keepLoggedInStr = await _secureStorage.read(key: _keepLoggedInKey);
    final wantsPersistentSession = keepLoggedInStr == 'true';

    if (wantsPersistentSession) {
      final reauthOk = await _attemptReauthentication();
      if (reauthOk) {
        return;
      }
    }

    await _clearSession();
    state = state.copyWith(clearUser: true, isLoading: false, clearError: true);
  }

  Future<bool> _attemptReauthentication() async {
    final identifier = await _secureStorage.read(key: _loginIdentifierKey);
    final password = await _secureStorage.read(key: _userPasswordKey);

    if (identifier == null || identifier.isEmpty || password == null) {
      return false;
    }

    try {
      final response = await _robleService.login(
        email: identifier.trim(),
        password: password,
      );

      if (response['success'] == true && response['data'] != null) {
        final userData = response['data'];
        final user = User(
          id: userData['_id']?.toString() ?? '',
          email: userData['email']?.toString() ?? '',
          firstName: userData['first_name']?.toString() ?? '',
          lastName: userData['last_name']?.toString() ?? '',
          username: userData['username']?.toString() ?? '',
          createdAt: userData['created_at'] != null
              ? DateTime.parse(userData['created_at'].toString())
              : DateTime.now(),
        );

        final accessToken = response['accessToken'] ?? response['access_token'];
        final refreshToken =
            response['refreshToken'] ?? response['refresh_token'];

        if (accessToken != null) {
          await _persistSessionTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            keepLoggedIn: true,
            email: user.email,
            identifier: identifier,
            password: password,
          );
        }

        state = state.copyWith(user: user, isLoading: false, clearError: true);
        return true;
      }
    } catch (e) {}

    return false;
  }
}

final robleServiceProvider = Provider<RobleService>((ref) {
  return RobleService();
});

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final robleService = ref.watch(robleServiceProvider);
  return AuthNotifier(robleService);
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authNotifierProvider).user;
});

final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(authNotifierProvider).isAuthenticated;
});

final authLoadingProvider = Provider<bool>((ref) {
  return ref.watch(authNotifierProvider).isLoading;
});

final accessTokenProvider = FutureProvider<String?>((ref) async {
  final authNotifier = ref.read(authNotifierProvider.notifier);
  return await authNotifier.getAccessToken();
});
