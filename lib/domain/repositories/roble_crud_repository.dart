import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/services/roble_service.dart';

typedef JsonMap = Map<String, dynamic>;
typedef FromJson<T> = T Function(JsonMap json);
typedef ToJson<T> = JsonMap Function(T model);
typedef IdSelector<T> = String Function(T model);

abstract class RobleCrudRepository<T> {
  RobleCrudRepository({
    required this.tableName,
    required this.fromJson,
    required this.toJson,
    required this.idSelector,
    RobleService? robleService,
  }) : _robleService = robleService ?? RobleService();

  final String tableName;
  final FromJson<T> fromJson;
  final ToJson<T> toJson;
  final IdSelector<T> idSelector;

  final RobleService _robleService;

  http.Client get _client => http.Client();

  Uri _uri(String action, [Map<String, String>? query]) {
    final baseUrl = _robleService.baseDatabaseUrl;
    final dbName = _robleService.databaseName;
    final base = '$baseUrl/$dbName/$action';
    return Uri.parse(base).replace(queryParameters: query);
  }

  Map<String, String> _headers(String accessToken) =>
      _robleService.authHeaders(accessToken);

  JsonMap _sanitizeRecord(JsonMap record, {bool removeIdIfEmpty = true}) {
    final sanitized = Map<String, dynamic>.from(record);
    sanitized.removeWhere((key, value) => value == null);
    if (removeIdIfEmpty) {
      final idValue = sanitized['_id'];
      if (idValue == null) {
        sanitized.remove('_id');
      } else if (idValue is String && idValue.isEmpty) {
        sanitized.remove('_id');
      }
    }
    return sanitized;
  }

  Future<T> create(T model, {required String accessToken}) async {
    final record = _sanitizeRecord(toJson(model));
    final payload = {
      'tableName': tableName,
      'records': [record],
    };

    final response = await _client.post(
      _uri('insert'),
      headers: _headers(accessToken),
      body: jsonEncode(payload),
    );

    final isSuccess = response.statusCode >= 200 && response.statusCode < 300;
    if (!isSuccess) {
      throw Exception(
        'ROBLE insert failed (${response.statusCode}): ${response.body}',
      );
    }

    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      data = null;
    }

    final insertedRecord = _parseInsertedRecord(data);
    if (insertedRecord != null) {
      return insertedRecord;
    }

    final insertedId = _parseInsertedId(data);
    if (insertedId != null) {
      final createdById = await getById(insertedId, accessToken: accessToken);
      if (createdById != null) {
        return createdById;
      }
    }

    final fallback = await _fallbackReadBack(record, accessToken);
    if (fallback != null) {
      return fallback;
    }

    throw Exception('Insert succeeded but record could not be read');
  }

  T? _parseInsertedRecord(dynamic data) {
    if (data is JsonMap) {
      final inserted = data['inserted'];
      if (inserted is List && inserted.isNotEmpty) {
        final first = inserted.first;
        if (first is Map<String, dynamic>) {
          return fromJson(Map<String, dynamic>.from(first));
        }
      }

      final dataList = data['data'];
      if (dataList is List && dataList.isNotEmpty) {
        final first = dataList.first;
        if (first is Map<String, dynamic>) {
          return fromJson(Map<String, dynamic>.from(first));
        }
      }
    }
    return null;
  }

  String? _parseInsertedId(dynamic data) {
    if (data is JsonMap) {
      final candidates = [
        data['inserted_id'],
        data['insertedId'],
        data['inserted_ids'],
        data['insertedIds'],
      ];
      for (final candidate in candidates) {
        if (candidate is String && candidate.isNotEmpty) {
          return candidate;
        }
        if (candidate is List && candidate.isNotEmpty) {
          final first = candidate.first;
          if (first is String && first.isNotEmpty) {
            return first;
          }
          if (first is Map<String, dynamic>) {
            final possibleId = first['_id'] ?? first['id'];
            if (possibleId is String && possibleId.isNotEmpty) {
              return possibleId;
            }
          }
        }
      }
    }
    return null;
  }

  Future<T?> _fallbackReadBack(
    Map<String, dynamic> sanitizedRecord,
    String accessToken,
  ) async {
    final idValue = sanitizedRecord['_id'];
    if (idValue is String && idValue.isNotEmpty) {
      final created = await getById(idValue, accessToken: accessToken);
      if (created != null) {
        return created;
      }
    }

    final fallbackFilters = <String, String>{};
    sanitizedRecord.forEach((key, value) {
      if (value == null) return;
      if (value is String && value.isNotEmpty) {
        fallbackFilters[key] = value;
      } else if (value is num || value is bool) {
        fallbackFilters[key] = value.toString();
      }
    });

    if (fallbackFilters.isEmpty) {
      return null;
    }

    try {
      final matches = await list(
        accessToken: accessToken,
        filters: fallbackFilters,
      );
      if (matches.isNotEmpty) {
        return matches.first;
      }
    } catch (_) {}

    return null;
  }

  Future<T?> getById(String id, {required String accessToken}) async {
    final results = await list(
      accessToken: accessToken,
      filters: {'_id': id},
    );
    return results.isEmpty ? null : results.first;
  }

  Future<List<T>> list({
    required String accessToken,
    Map<String, String>? filters,
  }) async {
    final query = {'tableName': tableName, ...?filters};
    final response = await _client.get(
      _uri('read', query),
      headers: _headers(accessToken),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'ROBLE read failed (${response.statusCode}): ${response.body}',
      );
    }

    final data = jsonDecode(response.body);
    final List<dynamic> rows;
    if (data is List) {
      rows = data;
    } else if (data is JsonMap && data['data'] is List) {
      rows = data['data'] as List;
    } else {
      rows = const [];
    }

    return rows
        .whereType<Map<String, dynamic>>()
        .map((row) => fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<T> update(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) async {
    final sanitized = _sanitizeRecord(updates, removeIdIfEmpty: false)
      ..remove('_id');
    if (sanitized.isEmpty) {
      throw Exception('Updates payload is empty');
    }

    final payload = {
      'tableName': tableName,
      'idColumn': '_id',
      'idValue': id,
      'updates': sanitized,
    };

    final response = await _client.put(
      _uri('update'),
      headers: _headers(accessToken),
      body: jsonEncode(payload),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(
        'ROBLE update failed (${response.statusCode}): ${response.body}',
      );
    }

    final refreshed = await getById(id, accessToken: accessToken);
    if (refreshed == null) {
      throw Exception('Record not found after update');
    }
    return refreshed;
  }

  Future<T> updateEntity(T model, {required String accessToken}) {
    return update(
      idSelector(model),
      toJson(model),
      accessToken: accessToken,
    );
  }

  Future<bool> delete(
    String id, {
    required String accessToken,
  }) async {
    final payload = {
      'tableName': tableName,
      'idColumn': '_id',
      'idValue': id,
    };

    final response = await _client.delete(
      _uri('delete'),
      headers: _headers(accessToken),
      body: jsonEncode(payload),
    );

    if (response.statusCode == 200 || response.statusCode == 202) {
      return true;
    }

    throw Exception(
      'ROBLE delete failed (${response.statusCode}): ${response.body}',
    );
  }
}
