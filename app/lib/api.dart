import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef Record = Map<String, dynamic>;

List<Record> records(Record data, String key) =>
    (data[key] as List).cast<Record>();

class ApiError implements Exception {
  const ApiError(this.message, {this.status});

  final String message;
  final int? status;
}

class Api {
  Api({http.Client? client}) : client = client ?? http.Client();

  final http.Client client;

  static String get baseUrl {
    const configured = String.fromEnvironment('CLASS_MANAGER_API');
    if (configured.isNotEmpty) return configured;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://127.0.0.1:8080';
  }

  Future<Record> send(
    String path, {
    String method = 'GET',
    Record? fields,
    String? token,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    if (kReleaseMode && uri.scheme != 'https') {
      throw const ApiError('This build needs an HTTPS server address.');
    }

    http.Response response;
    try {
      final request = http.Request(method, uri);
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      if (fields != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(fields);
      }

      final Duration timeout;
      if (uri.host.endsWith('.onrender.com')) {
        timeout = const Duration(seconds: 90);
      } else {
        timeout = const Duration(seconds: 12);
      }

      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiError('The server took too long to respond.');
    } on http.ClientException {
      throw const ApiError('Could not reach the class server.');
    }

    Record result;
    try {
      final responseText = utf8.decode(response.bodyBytes);
      result = jsonDecode(responseText) as Record;
    } on FormatException {
      throw const ApiError('The server returned an unreadable response.');
    } on TypeError {
      throw const ApiError('The server returned an unreadable response.');
    }

    if (response.statusCode >= 400) {
      final errorMessage = result['error'] as String? ?? 'The request failed.';
      throw ApiError(errorMessage, status: response.statusCode);
    }
    return result;
  }
}

class Account {
  const Account(this.api, this.token, this.role);

  final Api api;
  final String token;
  final String role;

  Future<Record> get(String path) => api.send(path, token: token);

  Future<Record> post(String path, [Record? data]) =>
      api.send(path, method: 'POST', fields: data, token: token);

  Future<Record> delete(String path) =>
      api.send(path, method: 'DELETE', token: token);
}
