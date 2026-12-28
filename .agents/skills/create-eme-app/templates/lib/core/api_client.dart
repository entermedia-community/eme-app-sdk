import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:eme_app_sdk/eme_app_sdk.dart'
    show SignedTokenProvider, authProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Calls the server's MediaDB JSON services (`/site/mediadb/services/...`).
///
/// Every request carries the SDK's signed login headers. Failures throw an
/// [ApiException] whose message can be shown to the user.
class ApiClient {
  ApiClient({required this.serverUrl, Dio? dio, SignedTokenProvider? signer})
    : _signer = signer ?? SignedTokenProvider.instance,
      _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 60),
            ),
          );

  final String serverUrl;
  final Dio _dio;
  final SignedTokenProvider _signer;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
  }) => _send('GET', path, query: query);

  Future<Map<String, dynamic>> postJson(
    String path, [
    Map<String, dynamic> body = const {},
  ]) => _send('POST', path, body: () => body);

  Future<Map<String, dynamic>> putJson(
    String path,
    Map<String, dynamic> body,
  ) => _send('PUT', path, body: () => body);

  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  /// Uploads files. [buildForm] runs again for a retry, because a [FormData]
  /// can only be sent once.
  Future<Map<String, dynamic>> postForm(
    String path,
    FormData Function() buildForm, {
    ProgressCallback? onProgress,
  }) => _send('POST', path, body: buildForm, onProgress: onProgress);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object Function()? body,
    ProgressCallback? onProgress,
    bool retried = false,
  }) async {
    final Response<String> response;
    try {
      response = await _dio.request<String>(
        '$serverUrl/site/mediadb/services/$path',
        queryParameters: query,
        data: body?.call(),
        onSendProgress: onProgress,
        options: Options(
          method: method,
          headers: await _signer.headers(),
          // The server answers text/json and sometimes HTML error pages, so
          // the body is decoded below.
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (e) {
      throw ApiException(switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => 'The server took too long to respond',
        _ => 'Cannot reach the server',
      });
    }

    final status = response.statusCode ?? 0;
    if (status == 401 && !retried) {
      // The signature may have expired: sign a new one and try once more.
      await _signer.clear();
      return _send(
        method,
        path,
        query: query,
        body: body,
        onProgress: onProgress,
        retried: true,
      );
    }

    final json = _decode(response.data);
    final envelope = json?['response'];
    final details = envelope is Map ? envelope['details'] : null;
    if (status < 200 || status >= 300) {
      throw ApiException(
        '${json?['error_description'] ?? json?['error'] ?? details ?? _statusMessage(status)}',
        statusCode: status,
      );
    }
    if (json == null) {
      throw ApiException('Unexpected response', statusCode: status);
    }
    if (envelope is Map && envelope['status'] == 'error') {
      throw ApiException(
        '${details ?? envelope['error'] ?? json['error'] ?? 'Server error'}',
        statusCode: status,
      );
    }
    return json;
  }

  static Map<String, dynamic>? _decode(String? text) {
    try {
      final value = jsonDecode(text ?? '');
      return value is Map<String, dynamic> ? value : null;
    } on FormatException {
      return null;
    }
  }

  static String _statusMessage(int status) => switch (status) {
    401 => 'Please sign in again',
    403 => 'You do not have permission to do this',
    404 => 'Not found',
    _ => 'Server error ($status)',
  };
}

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(serverUrl: emeServer),
);

/// Login headers for widgets that cannot await, such as `Image.network`.
final authHeadersProvider = FutureProvider<Map<String, String>>((ref) {
  ref.watch(authProvider.select((auth) => auth.user?.username));
  return SignedTokenProvider.instance.headers();
});
