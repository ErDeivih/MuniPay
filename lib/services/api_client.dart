import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  static const String _tokenKey = 'munipay_session_token';
  static const String _configuredBase = String.fromEnvironment('API_URL', defaultValue: '');

  String? _token;

  String? get token => _token;

  String get baseUrl {
    if (_configuredBase.isNotEmpty) {
      return _configuredBase.replaceAll(RegExp(r'/+$'), '');
    }
    if (kIsWeb) {
      return Uri.base.origin;
    }
    return 'http://localhost:8080';
  }

  Future<void> loadToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString(_tokenKey);
    } catch (_) {
      _token = null;
    }
  }

  Future<void> setToken(String? value) async {
    _token = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(_tokenKey);
      } else {
        await prefs.setString(_tokenKey, value);
      }
    } catch (_) {}
  }

  Uri _uri(String path, Map<String, dynamic>? query) {
    final base = Uri.parse('$baseUrl/');
    final relative = path.startsWith('/') ? path.substring(1) : path;
    final resolved = base.resolve(relative);
    if (query == null || query.isEmpty) return resolved;
    final params = <String, String>{};
    query.forEach((key, value) {
      if (value != null) params[key] = value.toString();
    });
    return resolved.replace(queryParameters: params.isEmpty ? null : params);
  }

  Map<String, String> _headers({bool json = true, String? contentType}) {
    final headers = <String, String>{};
    if (json) headers['Content-Type'] = 'application/json';
    if (contentType != null) headers['Content-Type'] = contentType;
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Future<dynamic> _handle(http.Response response) async {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      try {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        return response.body;
      }
    }
    String message = 'Error del servidor (${response.statusCode})';
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map && decoded['error'] != null) {
        message = decoded['error'].toString();
      }
    } catch (_) {
      if (response.body.isNotEmpty) message = response.body;
    }
    throw ApiException(response.statusCode, message);
  }

  Future<dynamic> _send(Future<http.Response> Function() send) async {
    try {
      final response = await send().timeout(const Duration(seconds: 30));
      return await _handle(response);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(0, 'No se pudo conectar con el servidor ($baseUrl). Comprueba que esté arrancado.');
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    return _send(() => http.get(_uri(path, query), headers: _headers(json: false)));
  }

  Future<dynamic> post(String path, [Object? body, Map<String, dynamic>? query]) {
    return _send(() => http.post(
          _uri(path, query),
          headers: _headers(),
          body: body == null ? null : jsonEncode(body),
        ));
  }

  Future<dynamic> patch(String path, [Object? body]) {
    return _send(() => http.patch(
          _uri(path, null),
          headers: _headers(),
          body: body == null ? null : jsonEncode(body),
        ));
  }

  Future<dynamic> delete(String path) {
    return _send(() => http.delete(_uri(path, null), headers: _headers(json: false)));
  }

  Future<dynamic> postBytes(String path, Uint8List bytes, {String contentType = 'image/jpeg'}) {
    return _send(() => http.post(
          _uri(path, null),
          headers: _headers(json: false, contentType: contentType),
          body: bytes,
        ));
  }
}
