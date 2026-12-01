import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../l10n/locale_provider.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    required this.baseUrl,
    this.languageCode = 'en',
    http.Client? client,
  }) : _client = client ?? http.Client();

  final Uri baseUrl;
  final String languageCode;
  final http.Client _client;

  Future<dynamic> get(String path, {String? accessToken}) {
    return _send('GET', path, accessToken: accessToken);
  }

  Future<dynamic> post(String path, {Object? body, String? accessToken}) {
    return _send('POST', path, body: body, accessToken: accessToken);
  }

  Future<dynamic> put(String path, {Object? body, String? accessToken}) {
    return _send('PUT', path, body: body, accessToken: accessToken);
  }

  Future<dynamic> patch(String path, {Object? body, String? accessToken}) {
    return _send('PATCH', path, body: body, accessToken: accessToken);
  }

  Future<dynamic> delete(String path, {String? accessToken}) {
    return _send('DELETE', path, accessToken: accessToken);
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    String? accessToken,
  }) async {
    final uri = baseUrl.resolve(path);
    final request = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Accept-Language'] = languageCode;

    if (accessToken != null) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 20));
      final response = await http.Response.fromStream(streamed);
      final decoded = response.body.isEmpty ? null : jsonDecode(response.body);

      if (response.statusCode >= 400) {
        if (decoded is Map<String, dynamic>) {
          throw ApiException(
            code: decoded['code'] as String? ?? 'request_failed',
            message: decoded['detail'] as String? ?? 'The request failed.',
            statusCode: response.statusCode,
          );
        }
        throw ApiException(
          code: 'request_failed',
          message: 'The request failed (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }

      return decoded;
    } on ApiException {
      rethrow;
    } on SocketException {
      throw const ApiException(
        code: 'network_error',
        message: 'Cannot reach the server. Check your connection.',
      );
    } on TimeoutException {
      throw const ApiException(
        code: 'network_timeout',
        message: 'The server took too long to respond.',
      );
    } on http.ClientException {
      throw const ApiException(
        code: 'network_error',
        message: 'Cannot reach the server. Check your connection.',
      );
    } on FormatException {
      throw const ApiException(
        code: 'invalid_response',
        message: 'The server returned an invalid response.',
      );
    }
  }
}

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    baseUrl: ref.watch(appConfigProvider).apiBaseUrl,
    languageCode: ref.watch(effectiveLanguageCodeProvider),
  ),
);
