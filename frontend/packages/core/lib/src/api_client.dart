import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show GoTrueClient, Supabase;

import 'config.dart';

/// Error from the Spring API in its one shape `{code,message,field,traceId}` (architecture.md §7).
class ApiFailure implements Exception {
  ApiFailure(this.code, this.message, {this.field, this.traceId});

  final String code;
  final String message;
  final String? field;
  final String? traceId;

  factory ApiFailure.from(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['code'] is String) {
      return ApiFailure(data['code'] as String, (data['message'] ?? '') as String,
          field: data['field'] as String?, traceId: data['traceId'] as String?);
    }
    return ApiFailure('NETWORK', 'Could not reach the server. Check your connection and try again.');
  }

  @override
  String toString() => 'ApiFailure($code, $message)';
}

/// Calls Spring with the Supabase access token; on 401 refreshes the session once and retries.
class ApiClient {
  ApiClient({Dio? dio, GoTrueClient? auth})
      : _auth = auth ?? Supabase.instance.client.auth,
        _dio = dio ?? Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl)) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = _auth.currentSession?.accessToken;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (e, handler) async {
        final retried = e.requestOptions.extra['retried'] == true;
        if (e.response?.statusCode != 401 || retried || _auth.currentSession == null) {
          return handler.next(e);
        }
        try {
          final refreshed = await _auth.refreshSession();
          final opts = e.requestOptions
            ..extra['retried'] = true
            ..headers['Authorization'] = 'Bearer ${refreshed.session!.accessToken}';
          handler.resolve(await _dio.fetch(opts));
        } catch (_) {
          handler.next(e);
        }
      },
    ));
  }

  final Dio _dio;
  final GoTrueClient _auth;

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get(path, queryParameters: query));

  /// [idempotencyKey]: the same key twice records one payment (architecture.md §7).
  Future<Map<String, dynamic>> post(String path, Object body, {String? idempotencyKey}) => _send(() => _dio.post(path,
      data: body, options: idempotencyKey == null ? null : Options(headers: {'Idempotency-Key': idempotencyKey})));

  Future<Map<String, dynamic>> put(String path, Object body) => _send(() => _dio.put(path, data: body));

  /// Multipart upload of one file under the form field `file`.
  Future<Map<String, dynamic>> postFile(String path, String filename, List<int> bytes) =>
      _send(() => _dio.post(path, data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)})));

  Future<Map<String, dynamic>> delete(String path) => _send(() => _dio.delete(path));

  /// GET that returns a JSON array (operator lists).
  Future<List<dynamic>> getList(String path) async {
    try {
      return (await _dio.get<List<dynamic>>(path)).data ?? const [];
    } on DioException catch (e) {
      throw ApiFailure.from(e);
    }
  }

  /// A file from Spring (PDF, Excel) with the user's token.
  Future<Uint8List> getBytes(String path, {Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.get<List<int>>(path, queryParameters: query, options: Options(responseType: ResponseType.bytes));
      return Uint8List.fromList(res.data!);
    } on DioException catch (e) {
      // error bodies arrive as bytes here; decode them to get the usual {code,message}
      final data = e.response?.data;
      if (data is List<int>) {
        try {
          final j = jsonDecode(utf8.decode(data)) as Map<String, dynamic>;
          throw ApiFailure(j['code'] as String, j['message'] as String, traceId: j['traceId'] as String?);
        } on FormatException {
          // not JSON: fall through to the generic message
        }
      }
      throw ApiFailure.from(e);
    }
  }

  /// Upload to Supabase Storage with a signed URL from `POST /files/upload-url` (no app token: the URL is the permission).
  Future<void> putToStorage(String url, List<int> bytes, String contentType) async {
    try {
      await Dio().put(url, data: Uint8List.fromList(bytes),
          options: Options(headers: {'Content-Type': contentType}));
    } on DioException catch (e) {
      throw ApiFailure.from(e);
    }
  }

  Future<Map<String, dynamic>> _send(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      // 204 No Content (every PUT / DELETE) arrives as '' — not a Map, and not an error
      final data = res.data;
      return data is Map ? data.cast<String, dynamic>() : const {};
    } on DioException catch (e) {
      throw ApiFailure.from(e);
    }
  }
}
