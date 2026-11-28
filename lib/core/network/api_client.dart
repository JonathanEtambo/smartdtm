import 'dart:async' as async;
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../api/api_response.dart';
import '../config/environment.dart';
import '../errors/app_exception.dart';

class ApiClient {
  ApiClient(this.config, {http.Client? client})
    : _client = client ?? http.Client();
  final ApiConfig config;
  final http.Client _client;
  Future<ApiResponse<Object?>> get(
    String path, {
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse(
      '${config.baseUrl}$path',
    ).replace(queryParameters: query);
    try {
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(config.receiveTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = switch (response.statusCode) {
          401 => 'Unauthorized',
          403 => 'Forbidden',
          404 => 'Resource not found',
          422 => 'Invalid data',
          429 => 'Too many requests',
          _ when response.statusCode >= 500 => 'Server unavailable',
          _ => 'Request failed',
        };
        throw ServerException(message, response.statusCode);
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const InvalidResponseException('Invalid response envelope');
      }
      final envelope = ApiResponse<Object?>.fromJson(decoded, (value) => value);
      if (!envelope.success) {
        throw ServerException(
          'Server rejected the request',
          response.statusCode,
        );
      }
      return envelope;
    } on async.TimeoutException {
      throw const TimeoutException('Request timed out');
    } on SocketException {
      throw const NetworkException('Network unavailable');
    } on FormatException {
      throw const InvalidResponseException('Malformed JSON');
    }
  }

  Future<ApiResponse<Object?>> post(String path, {Object? body}) async {
    final uri = Uri.parse('${config.baseUrl}$path');
    try {
      final response = await _client
          .post(
            uri,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(body ?? const <String, Object?>{}),
          )
          .timeout(config.receiveTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ServerException('Request failed', response.statusCode);
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const InvalidResponseException('Invalid response envelope');
      }
      return ApiResponse<Object?>.fromJson(decoded, (value) => value);
    } on async.TimeoutException {
      throw const TimeoutException('Request timed out');
    } on SocketException {
      throw const NetworkException('Network unavailable');
    } on FormatException {
      throw const InvalidResponseException('Malformed JSON');
    }
  }

  void close() => _client.close();
}
