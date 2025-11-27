// ignore_for_file: empty_catches

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class RobleService {
  static const String _fallbackAuthUrl =
      'https://roble-api.openlab.uninorte.edu.co/auth';
  static const String _fallbackDbUrl =
      'https://roble-api.openlab.uninorte.edu.co/database';
  static const String _fallbackDbName = 'courseven_66a52df881';

  static const Set<String> _userTableColumns = {
    '_id',
    'email',
    'first_name',
    'last_name',
    'created_at',
    'is_active',
    'username',
  };

  String? _cachedAuthUrl;
  String? _cachedDbUrl;
  String? _cachedDbName;
  String? _cachedReadonlyEmail;
  String? _cachedReadonlyPassword;
  bool _envInitialized = false;

  String? _env(String key) {
    if (!_envInitialized) {
      if (dotenv.isInitialized) {
        _envInitialized = true;
      } else {
        return null;
      }
    }
    try {
      return dotenv.maybeGet(key);
    } catch (e) {
      return null;
    }
  }

  String get _baseAuthUrl {
    _cachedAuthUrl ??= _env('ROBLE_AUTH_BASE_URL') ?? _fallbackAuthUrl;
    return _cachedAuthUrl!;
  }

  String get baseDatabaseUrl {
    if (_cachedDbUrl == null) {
      var raw = _env('ROBLE_DB_BASE_URL') ?? _fallbackDbUrl;
      var normalized = raw.trim();

      while (normalized.endsWith('/')) {
        normalized = normalized.substring(0, normalized.length - 1);
      }

      const seg = '/database';
      if (!normalized.endsWith(seg)) {
        final idx = normalized.indexOf(seg);
        if (idx >= 0) {
          normalized = normalized.substring(0, idx + seg.length);
        } else {
          normalized = '$normalized$seg';
        }
      }
      _cachedDbUrl = normalized;
    }
    return _cachedDbUrl!;
  }

  String get _baseDatabaseUrl => baseDatabaseUrl;

  String get databaseName {
    _cachedDbName ??= _env('ROBLE_DB_NAME') ?? _fallbackDbName;
    return _cachedDbName!;
  }

  String get _dbName => databaseName;

  Map<String, String> get _baseHeaders => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  Map<String, String> authHeaders(String token) => {
        ..._baseHeaders,
        'Authorization': 'Bearer $token',
      };

  Map<String, String> _authHeaders(String token) => authHeaders(token);

  Map<String, dynamic> _normalizeUserRecord(Map<String, dynamic> raw) {
    final normalized = <String, dynamic>{};

    for (final column in _userTableColumns) {
      if (raw.containsKey(column)) {
        normalized[column] = raw[column];
      }
    }

    normalized['_id'] = normalized['_id'] ?? raw['id'] ?? raw['_id'] ?? '';
    normalized['email'] = normalized['email'] ?? raw['email'] ?? '';
    normalized['first_name'] =
        normalized['first_name'] ?? raw['firstName'] ?? raw['name'] ?? '';
    normalized['last_name'] = normalized['last_name'] ?? raw['lastName'] ?? '';
    normalized['created_at'] = normalized['created_at'] ??
        raw['created_at'] ??
        raw['createdAt'] ??
        DateTime.now().toIso8601String();
    normalized['is_active'] =
        normalized['is_active'] ?? raw['is_active'] ?? raw['isActive'] ?? true;
    normalized['username'] = normalized['username'] ?? raw['username'] ?? '';

    return normalized;
  }

  Map<String, dynamic> _buildUserInsertRecord({
    required String email,
    required String firstName,
    required String lastName,
    required String username,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return {
      'email': email,
      'first_name': firstName,
      'last_name': lastName,
      'username': username,
      'is_active': isActive ?? true,
      'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
    };
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      if (kDebugMode) {}

      final isEmail = email.contains('@');
      String emailForAuth;

      if (isEmail) {
        emailForAuth = email;
      } else {
        final roEmail = _env('ROBLE_READONLY_EMAIL');
        final roPass = _env('ROBLE_READONLY_PASSWORD');
        if (roEmail == null || roPass == null) {
          throw Exception(
              'Faltan ROBLE_READONLY_EMAIL o ROBLE_READONLY_PASSWORD en .env');
        }
        final tempAuthResponse = await loginAuth(
          email: roEmail,
          password: roPass,
        );

        final tempToken = tempAuthResponse['accessToken'];
        if (tempToken == null) {
          throw Exception('No se pudo obtener token temporal');
        }
        final url = '$_baseDatabaseUrl/$_dbName/read';
        final response = await http.get(
          Uri.parse('$url?tableName=users&username=$email'),
          headers: _authHeaders(tempToken),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data is List && data.isNotEmpty) {
            final userData = data[0] as Map<String, dynamic>;
            emailForAuth = userData['email'];
          } else {
            throw Exception('Usuario no encontrado');
          }
        } else {
          throw Exception('Error buscando usuario por username');
        }
      }
      final authResponse =
          await loginAuth(email: emailForAuth, password: password);

      final accessToken = authResponse['accessToken'];
      if (accessToken == null) {
        throw Exception('No se recibió token de acceso del auth');
      }
      final url = '$_baseDatabaseUrl/$_dbName/read';
      final response = await http.get(
        Uri.parse('$url?tableName=users&email=$emailForAuth'),
        headers: _authHeaders(accessToken),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List && data.isNotEmpty) {
          final completeUserData =
              _normalizeUserRecord(data[0] as Map<String, dynamic>);

          if (kDebugMode) {}
          return {
            'success': true,
            'accessToken': accessToken,
            'refreshToken': authResponse['refreshToken'],
            'access_token': accessToken,
            'refresh_token': authResponse['refreshToken'],
            'data': completeUserData,
            'user': completeUserData,
          };
        } else {
          throw Exception('Usuario no encontrado en tabla users');
        }
      } else {
        throw Exception('Error buscando datos del usuario');
      }
    } catch (e) {
      throw Exception('Credenciales inválidas');
    }
  }

  Future<String> _getTempAccessToken() async {
    try {
      _cachedReadonlyEmail ??= _env('ROBLE_READONLY_EMAIL');
      _cachedReadonlyPassword ??= _env('ROBLE_READONLY_PASSWORD');

      if (_cachedReadonlyEmail == null || _cachedReadonlyPassword == null) {
        throw Exception(
            'Faltan ROBLE_READONLY_EMAIL o ROBLE_READONLY_PASSWORD en .env');
      }
      final auth = await loginAuth(
        email: _cachedReadonlyEmail!,
        password: _cachedReadonlyPassword!,
      );
      final token = auth['accessToken'];
      if (token == null) throw Exception('No se pudo obtener token temporal');
      return token;
    } catch (e) {
      throw Exception('Error obteniendo token temporal: $e');
    }
  }

  Future<bool> isEmailAvailable(String email) async {
    final normalized = email.trim().toLowerCase();
    final baseUrl = '$_baseDatabaseUrl/$_dbName/read';
    if (kDebugMode) {}

    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final token = await _getTempAccessToken();
        final uri = Uri.parse('$baseUrl?tableName=users&email=$normalized');
        final response = await http.get(uri, headers: _authHeaders(token));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data is List) {
            final count = data.length;
            final available = count == 0;
            return available;
          } else {}
        } else if (response.statusCode == 401 || response.statusCode == 403) {
        } else {}
      } catch (e) {}

      await Future.delayed(const Duration(milliseconds: 200));
    }
    return false;
  }

  Future<bool> isUsernameAvailable(String username) async {
    final raw = username.trim();

    final candidate = raw;
    final baseUrl = '$_baseDatabaseUrl/$_dbName/read';
    if (kDebugMode) {}

    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final token = await _getTempAccessToken();
        final uri = Uri.parse('$baseUrl?tableName=users&username=$candidate');
        final response = await http.get(uri, headers: _authHeaders(token));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data is List) {
            final count = data.length;
            final available = count == 0;
            return available;
          } else {}
        } else if (response.statusCode == 401 || response.statusCode == 403) {
        } else {}
      } catch (e) {}

      await Future.delayed(const Duration(milliseconds: 200));
    }
    return false;
  }

  Future<bool> robleHealthCheck() async {
    try {
      final token = await _getTempAccessToken();
      final uri =
          Uri.parse('$_baseDatabaseUrl/$_dbName/read?tableName=users&_limit=1');
      final resp = await http.get(uri, headers: _authHeaders(token));

      final ok = resp.statusCode == 200;
      return ok;
    } catch (e) {
      return false;
    }
  }

  Uri _dbReadUri(String table, [Map<String, String>? query]) {
    final params = {'tableName': table, ...?query};
    return Uri.parse('$_baseDatabaseUrl/$_dbName/read')
        .replace(queryParameters: params);
  }

  Future<List<Map<String, dynamic>>> readCoursesByTeacher({
    required String accessToken,
    required String teacherId,
    int? limit,
  }) async {
    try {
      final qp = {
        'teacher_id': teacherId,
        if (limit != null) '_limit': '$limit',
      };
      final uri = _dbReadUri('courses', qp);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) {
          return data.cast<Map<String, dynamic>>();
        }
        return const [];
      }
      throw Exception('DB read courses failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> insertCourse({
    required String accessToken,
    required Map<String, dynamic> record,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/insert';
      final resp = await http.post(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
        body: jsonEncode({
          'tableName': 'courses',
          'records': [record],
        }),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB insert course failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> updateCourse({
    required String accessToken,
    required String id,
    required Map<String, dynamic> updates,
  }) async {
    try {
      final baseUrl = _baseDatabaseUrl;
      final primaryUrl = '$baseUrl/$_dbName/update';
      final payload = {
        'tableName': 'courses',
        'idColumn': '_id',
        'idValue': id,
        'updates': updates,
      };
      final resp = await http.put(
        Uri.parse(primaryUrl),
        headers: _authHeaders(accessToken),
        body: jsonEncode(payload),
      );

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }

      if (resp.statusCode == 404) {
        String altBase = baseUrl.endsWith('/database')
            ? baseUrl.substring(0, baseUrl.length - '/database'.length)
            : baseUrl;

        final altUrl = '$altBase/$_dbName/update';
        if (altUrl != primaryUrl) {
          final resp2 = await http.put(
            Uri.parse(altUrl),
            headers: _authHeaders(accessToken),
            body: jsonEncode(payload),
          );
          if (resp2.statusCode == 200 || resp2.statusCode == 201) {
            final data = jsonDecode(resp2.body);
            return data is Map<String, dynamic> ? data : {'data': data};
          }
        } else {}
      }

      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB update course failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> readCourses({
    required String accessToken,
    Map<String, String>? query,
  }) async {
    try {
      final uri = _dbReadUri('courses', query);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data.cast<Map<String, dynamic>>();
        return const [];
      }
      throw Exception('DB read courses failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> readCoursesByJoinCode({
    required String accessToken,
    required String joinCode,
  }) async {
    return readCourses(
        accessToken: accessToken, query: {'join_code': joinCode});
  }

  Future<List<Map<String, dynamic>>> readCategories({
    required String accessToken,
    Map<String, String>? query,
  }) async {
    try {
      final uri = _dbReadUri('categories', query);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data.cast<Map<String, dynamic>>();
        return const [];
      }
      throw Exception('DB read categories failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> insertCategory({
    required String accessToken,
    required Map<String, dynamic> record,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/insert';
      final resp = await http.post(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
        body: jsonEncode({
          'tableName': 'categories',
          'records': [record],
        }),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB insert category failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> updateCategory({
    required String accessToken,
    required String id,
    required Map<String, dynamic> updates,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/update';
      final payload = {
        'tableName': 'categories',
        'filter': {'_id': id},
        'updates': updates,
      };
      final resp = await http.post(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
        body: jsonEncode(payload),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB update category failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> readGroups({
    required String accessToken,
    Map<String, String>? query,
  }) async {
    try {
      final uri = _dbReadUri('groups', query);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data.cast<Map<String, dynamic>>();
        return const [];
      }
      throw Exception('DB read groups failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> insertGroup({
    required String accessToken,
    required Map<String, dynamic> record,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/insert';
      final resp = await http.post(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
        body: jsonEncode({
          'tableName': 'groups',
          'records': [record],
        }),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB insert group failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> updateGroup({
    required String accessToken,
    required String id,
    required Map<String, dynamic> updates,
  }) async {
    try {
      final baseUrl = _baseDatabaseUrl;
      final primaryUrl = '$baseUrl/$_dbName/update';
      final payload = {
        'tableName': 'groups',
        'idColumn': '_id',
        'idValue': id,
        'updates': updates,
      };
      if (kDebugMode) {}
      final resp = await http.put(
        Uri.parse(primaryUrl),
        headers: _authHeaders(accessToken),
        body: jsonEncode(payload),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      if (resp.statusCode == 404) {
        String altBase = baseUrl.endsWith('/database')
            ? baseUrl.substring(0, baseUrl.length - '/database'.length)
            : baseUrl;
        final altUrl = '$altBase/$_dbName/update';
        if (altUrl != primaryUrl) {
          final resp2 = await http.put(
            Uri.parse(altUrl),
            headers: _authHeaders(accessToken),
            body: jsonEncode(payload),
          );
          if (resp2.statusCode == 200 || resp2.statusCode == 201) {
            final data = jsonDecode(resp2.body);
            return data is Map<String, dynamic> ? data : {'data': data};
          }
        }
      }
      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB update group failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> readEnrollments({
    required String accessToken,
    Map<String, String>? query,
  }) async {
    try {
      final uri = _dbReadUri('enrollments', query);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data.cast<Map<String, dynamic>>();
        return const [];
      } else if (resp.statusCode == 401) {
        throw Exception('Token de acceso expirado o inválido (401)');
      } else if (resp.statusCode == 403) {
        throw Exception('Acceso denegado para leer inscripciones (403)');
      }
      throw Exception('DB read enrollments failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> readActivities({
    required String accessToken,
    Map<String, String>? query,
  }) async {
    try {
      final uri = _dbReadUri('activities', query);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data.cast<Map<String, dynamic>>();
        return const [];
      }
      throw Exception('DB read activities failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> insertActivity({
    required String accessToken,
    required Map<String, dynamic> record,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/insert';
      final payload = {
        'tableName': 'activities',
        'records': [record],
      };
      final resp = await http.post(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
        body: jsonEncode(payload),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB insert activity failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> updateActivity({
    required String accessToken,
    required String id,
    required Map<String, dynamic> updates,
  }) async {
    try {
      final baseUrl = _baseDatabaseUrl;
      final primaryUrl = '$baseUrl/$_dbName/update';
      final payload = {
        'tableName': 'activities',
        'idColumn': '_id',
        'idValue': id,
        'updates': updates,
      };
      final resp = await http.put(
        Uri.parse(primaryUrl),
        headers: _authHeaders(accessToken),
        body: jsonEncode(payload),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }

      if (resp.statusCode == 404) {
        String altBase = baseUrl.endsWith('/database')
            ? baseUrl.substring(0, baseUrl.length - '/database'.length)
            : baseUrl;
        final altUrl = '$altBase/$_dbName/update';
        if (altUrl != primaryUrl) {
          final resp2 = await http.put(
            Uri.parse(altUrl),
            headers: _authHeaders(accessToken),
            body: jsonEncode(payload),
          );
          if (resp2.statusCode == 200 || resp2.statusCode == 201) {
            final data = jsonDecode(resp2.body);
            return data is Map<String, dynamic> ? data : {'data': data};
          }
        }
      }

      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB update activity failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> readMemberships({
    required String accessToken,
    Map<String, String>? query,
  }) async {
    try {
      final uri = _dbReadUri('memberships', query);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data.cast<Map<String, dynamic>>();
        return const [];
      }
      throw Exception('DB read memberships failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> readTable({
    required String accessToken,
    required String table,
    Map<String, String>? query,
    bool suppressErrorLog = false,
  }) async {
    try {
      final uri = _dbReadUri(table, query);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data.cast<Map<String, dynamic>>();
        return const [];
      }
      throw Exception('DB read $table failed: ${resp.statusCode}');
    } catch (e) {
      if (!suppressErrorLog) {}
      rethrow;
    }
  }

  Future<Map<String, dynamic>> insertTable({
    required String accessToken,
    required String table,
    required List<Map<String, dynamic>> records,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/insert';
      final payload = {'tableName': table, 'records': records};
      final resp = await http.post(Uri.parse(url),
          headers: _authHeaders(accessToken), body: jsonEncode(payload));
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      throw Exception('DB insert $table failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> updateRow({
    required String accessToken,
    required String table,
    required String id,
    required Map<String, dynamic> updates,
  }) async {
    try {
      final baseUrl = _baseDatabaseUrl;
      final primaryUrl = '$baseUrl/$_dbName/update';
      final payload = {
        'tableName': table,
        'idColumn': '_id',
        'idValue': id,
        'updates': updates,
      };
      final resp = await http.put(Uri.parse(primaryUrl),
          headers: _authHeaders(accessToken), body: jsonEncode(payload));
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }

      if (resp.statusCode == 404) {
        String altBase = baseUrl.endsWith('/database')
            ? baseUrl.substring(0, baseUrl.length - '/database'.length)
            : baseUrl;
        final altUrl = '$altBase/$_dbName/update';
        if (altUrl != primaryUrl) {
          final resp2 = await http.put(
            Uri.parse(altUrl),
            headers: _authHeaders(accessToken),
            body: jsonEncode(payload),
          );
          if (resp2.statusCode == 200 || resp2.statusCode == 201) {
            final data = jsonDecode(resp2.body);
            return data is Map<String, dynamic> ? data : {'data': data};
          }
        }
      }

      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB update $table failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> insertMembership({
    required String accessToken,
    required Map<String, dynamic> record,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/insert';
      final payload = {
        'tableName': 'memberships',
        'records': [record],
      };

      final resp = await http.post(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
        body: jsonEncode(payload),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB insert membership failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> insertEnrollment({
    required String accessToken,
    required Map<String, dynamic> record,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/insert';
      final resp = await http.post(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
        body: jsonEncode({
          'tableName': 'enrollments',
          'records': [record],
        }),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        return data is Map<String, dynamic> ? data : {'data': data};
      }
      final err = resp.body.isNotEmpty ? resp.body : 'unknown error';
      throw Exception('DB insert enrollment failed: ${resp.statusCode} $err');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> loginAuth({
    required String email,
    required String password,
  }) async {
    try {
      final url = '$_baseAuthUrl/$_dbName/login';

      final response = await http.post(
        Uri.parse(url),
        headers: _baseHeaders,
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        return {
          'success': true,
          'accessToken': data['accessToken'],
          'refreshToken': data['refreshToken'],
          'access_token': data['accessToken'],
          'refresh_token': data['refreshToken'],
        };
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['message'] ?? 'Error en login auth');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  Future<Map<String, dynamic>> verifyToken({
    required String accessToken,
  }) async {
    try {
      final url = '$_baseAuthUrl/$_dbName/verify-token';

      final response = await http.get(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data is Map<String, dynamic>
            ? data
            : {'valid': true, 'data': data};
      } else {
        return {'valid': false};
      }
    } catch (e) {
      return {'valid': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> signup({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final url = '$_baseAuthUrl/$_dbName/signup';

      final response = await http.post(
        Uri.parse(url),
        headers: _baseHeaders,
        body: jsonEncode({
          'email': email,
          'password': password,
          'name': name,
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data;
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['message'] ?? 'Error en registro');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  Future<Map<String, dynamic>> verifyEmail({
    required String email,
    required String code,
  }) async {
    try {
      final url = '$_baseAuthUrl/$_dbName/verify-email';

      final response = await http.post(
        Uri.parse(url),
        headers: _baseHeaders,
        body: jsonEncode({
          'email': email,
          'code': code,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        if (response.statusCode == 201 && data.containsKey('message')) {
          data['success'] = true;
        }
        return data;
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['message'] ?? 'Código de verificación inválido');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  Future<Map<String, dynamic>> signupDirect({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final url = '$_baseAuthUrl/$_dbName/signup-direct';

      final response = await http.post(
        Uri.parse(url),
        headers: _baseHeaders,
        body: jsonEncode({
          'email': email,
          'password': password,
          'name': name,
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data;
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['message'] ?? 'Error en registro');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  Future<Map<String, dynamic>> requestPasswordReset({
    required String email,
  }) async {
    try {
      final url = '$_baseAuthUrl/$_dbName/forgot-password';
      final response = await http.post(
        Uri.parse(url),
        headers: _baseHeaders,
        body: jsonEncode({
          'email': email,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'message':
              data['message'] ?? 'Código de recuperación enviado al email',
          'data': data,
        };
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['message'] ?? 'Error solicitando reset');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  Future<Map<String, dynamic>> completePasswordReset({
    required String resetUrl,
    required String newPassword,
  }) async {
    try {
      final token = extractTokenFromResetUrl(resetUrl);
      if (token == null) {
        throw Exception(
            'URL inválida. Asegúrate de copiar el enlace completo del email.');
      }

      final isValidToken = await validateResetToken(token);
      if (!isValidToken) {
        throw Exception(
            'El enlace ha expirado o es inválido. Solicita un nuevo enlace.');
      }

      final result =
          await resetPassword(token: token, newPassword: newPassword);

      return result;
    } catch (e) {
      rethrow;
    }
  }

  String? extractTokenFromResetUrl(String url) {
    try {
      final uri = Uri.tryParse(url);
      if (uri == null) {
        return null;
      }

      if (!uri.host.contains('roble.openlab.uninorte.edu.co') ||
          !uri.path.contains('reset-password')) {
        return null;
      }

      final token = uri.queryParameters['token'];
      if (token == null || token.isEmpty) {
        return null;
      }

      return token;
    } catch (e) {
      return null;
    }
  }

  Future<bool> validateResetToken(String token) async {
    try {
      final url = '$_baseAuthUrl/$_dbName/reset-password';
      final response = await http.post(
        Uri.parse(url),
        headers: _baseHeaders,
        body: jsonEncode({
          'token': token,
          'newPassword': '',
        }),
      );

      if (response.statusCode == 400) {
        final error = jsonDecode(response.body);
        final message = error['message'] ?? '';

        if (message.toLowerCase().contains('password') ||
            message.toLowerCase().contains('contraseña')) {
          return true;
        }

        if (message.toLowerCase().contains('token') ||
            message.toLowerCase().contains('invalid') ||
            message.toLowerCase().contains('expired')) {
          return false;
        }
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, dynamic>> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    try {
      final url = '$_baseAuthUrl/$_dbName/reset-password';
      final response = await http.post(
        Uri.parse(url),
        headers: _baseHeaders,
        body: jsonEncode({
          'token': token,
          'newPassword': newPassword,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        return {
          'success': true,
          'message': 'Contraseña cambiada exitosamente',
          'data': data,
        };
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['message'] ?? 'Error cambiando contraseña');
      }
    } catch (e) {
      throw Exception('Error cambiando contraseña: $e');
    }
  }

  Future<Map<String, dynamic>> createUserInDatabase({
    required String accessToken,
    required String email,
    required String firstName,
    required String lastName,
    required String username,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/insert';

      final response = await http.post(
        Uri.parse(url),
        headers: _authHeaders(accessToken),
        body: jsonEncode({
          'tableName': 'users',
          'records': [
            _buildUserInsertRecord(
              email: email,
              firstName: firstName,
              lastName: lastName,
              username: username,
            ),
          ]
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        if (data is Map<String, dynamic>) {
          final inserted = data['inserted'];
          final skipped = data['skipped'];
          if (inserted is List && inserted.isNotEmpty) {
            return data;
          }
          String reason = 'Insert no realizó ninguna inserción';
          if (skipped is List && skipped.isNotEmpty) {
            final r = skipped
                .map((e) => e is Map ? e['reason'] : null)
                .whereType<String>()
                .join(' | ');
            if (r.isNotEmpty) reason = r;
          }
          throw Exception(reason);
        }
        return data;
      } else {
        final error = jsonDecode(response.body);
        throw Exception(
            error['message'] ?? 'Error creando usuario en database');
      }
    } catch (e) {
      throw Exception('Error creando usuario en database: $e');
    }
  }

  Future<Map<String, dynamic>> getUserProfile() async {
    try {
      return {
        'success': true,
        'data': {
          'id': 'temp_user_id',
          'email': 'temp@example.com',
          'firstName': 'Usuario',
          'lastName': 'Temporal',
          'username': 'temp_user',
          'created_at': DateTime.now().toIso8601String(),
        }
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Error obteniendo perfil: $e',
      };
    }
  }

  Future<List<Map<String, dynamic>>> readUsers({
    required String accessToken,
    Map<String, String>? query,
  }) async {
    try {
      final uri = _dbReadUri('users', query);
      final resp = await http.get(uri, headers: _authHeaders(accessToken));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data.cast<Map<String, dynamic>>();
        return const [];
      }
      throw Exception('DB read users failed: ${resp.statusCode}');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> getUserFromDatabase({
    required String accessToken,
    required String email,
  }) async {
    try {
      final url = '$_baseDatabaseUrl/$_dbName/read';

      final response = await http.get(
        Uri.parse('$url?tableName=users&email=$email'),
        headers: _authHeaders(accessToken),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List && data.isNotEmpty) {
          final userData =
              _normalizeUserRecord(data[0] as Map<String, dynamic>);
          return userData;
        } else {}
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> refreshAccessToken(String refreshToken) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseAuthUrl/$_dbName/refresh-token'),
        headers: _baseHeaders,
        body: jsonEncode({
          'refreshToken': refreshToken,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (response.body.isEmpty) {
          return null;
        }
        final data = jsonDecode(response.body);
        return {
          'accessToken': data['accessToken'] ?? data['access_token'],
          'refreshToken': data['refreshToken'] ?? data['refresh_token'],
        };
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }
}
