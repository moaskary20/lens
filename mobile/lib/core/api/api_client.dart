import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:lens/core/config.dart';
import 'package:lens/core/session_store.dart';

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? LensConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;

  Future<({List<int> bytes, String filename})> getFile(String path) async {
    final email = SessionStore.instance.email?.trim();
    final response = await _client
        .get(
          Uri.parse('$_baseUrl$path'),
          headers: {
            'Accept': '*/*',
            if (email != null && email.isNotEmpty) 'X-Lens-Client': email,
          },
        )
        .timeout(const Duration(minutes: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        _errorMessage(response, path),
        statusCode: response.statusCode,
      );
    }
    return (
      bytes: response.bodyBytes,
      filename: _filenameFrom(response.headers['content-disposition'], path),
    );
  }

  Future<Map<String, dynamic>> getJson(String path) async {
    final response = await _client
        .get(Uri.parse('$_baseUrl$path'), headers: _headers)
        .timeout(const Duration(seconds: 8));
    return _decode(response, path);
  }

  Future<Map<String, dynamic>> postJson(String path, [Map<String, dynamic>? body]) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl$path'),
          headers: _headers,
          body: jsonEncode(body ?? const <String, dynamic>{}),
        )
        .timeout(const Duration(seconds: 8));
    return _decode(response, path);
  }

  Future<Map<String, dynamic>> postForm(
    String path,
    Map<String, dynamic> body, {
    List<http.MultipartFile> files = const [],
    void Function(int sent, int total)? onProgress,
  }) async {
    final request = _ProgressMultipartRequest(
      'POST',
      Uri.parse('$_baseUrl$path'),
      onProgress: onProgress,
    );
    request.headers.addAll({
      'Accept': 'application/json',
      if (SessionStore.instance.email != null) 'X-Lens-Client': SessionStore.instance.email!,
    });
    _writeFields(request, body);
    request.files.addAll(files);
    final streamed = await _client.send(request).timeout(const Duration(minutes: 5));
    return _decode(await http.Response.fromStream(streamed), path);
  }

  Future<Map<String, dynamic>> uploadFile(
    String path, {
    required String filePath,
    required String filename,
    String field = 'file',
    Map<String, String> fields = const {},
    void Function(int sent, int total)? onProgress,
  }) async {
    final request = _ProgressMultipartRequest(
      'POST',
      Uri.parse('$_baseUrl$path'),
      onProgress: onProgress,
    );
    request.headers.addAll({
      'Accept': 'application/json',
      if (SessionStore.instance.email != null)
        'X-Lens-Client': SessionStore.instance.email!,
    });
    request.fields.addAll(fields);
    request.files.add(
      await http.MultipartFile.fromPath(field, filePath, filename: filename),
    );
    final streamed = await _client
        .send(request)
        .timeout(const Duration(minutes: 20));
    return _decode(await http.Response.fromStream(streamed), path);
  }

  void _writeFields(http.MultipartRequest request, Map<String, dynamic> body, [String? prefix]) {
    body.forEach((key, value) {
      final name = prefix == null ? key : '$prefix[$key]';
      if (value == null) {
        return;
      }
      if (value is Map<String, dynamic>) {
        _writeFields(request, value, name);
        return;
      }
      if (value is List) {
        for (var index = 0; index < value.length; index++) {
          final item = value[index];
          if (item is Map<String, dynamic>) {
            _writeFields(request, item, '$name[$index]');
          } else if (item != null) {
            request.fields['$name[$index]'] = '$item';
          }
        }
        return;
      }
      request.fields[name] = value is bool ? (value ? '1' : '0') : '$value';
    });
  }

  Future<Map<String, dynamic>> deleteJson(String path, {Map<String, dynamic>? body}) async {
    final response = await _client
        .delete(
          Uri.parse('$_baseUrl$path'),
          headers: _headers,
          body: body == null ? null : jsonEncode(body),
        )
        .timeout(Duration(seconds: path == '/app/account' ? 30 : 8));
    return _decode(response, path);
  }

  Map<String, String> get _headers {
    final email = SessionStore.instance.email?.trim();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (email != null && email.isNotEmpty) 'X-Lens-Client': email,
    };
  }

  String _errorMessage(http.Response response, String path) {
    var message = 'Request failed (${response.statusCode}) for $path';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final errors = decoded['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) {
            return first.first.toString();
          }
          if (first != null) {
            return first.toString();
          }
        } else if (decoded['message'] != null) {
          return decoded['message'].toString();
        }
      }
    } catch (_) {}
    return message;
  }

  String _filenameFrom(String? disposition, String path) {
    if (disposition != null && disposition.isNotEmpty) {
      final starred = RegExp(
        r"filename\*=(?:UTF-8''|utf-8'')([^;]+)",
        caseSensitive: false,
      ).firstMatch(disposition);
      if (starred != null) {
        return Uri.decodeFull(starred.group(1)!.trim());
      }
      final named = RegExp(
        r'filename="?([^";]+)"?',
        caseSensitive: false,
      ).firstMatch(disposition);
      if (named != null) {
        return named.group(1)!.trim();
      }
    }
    final parts = path.split('/').where((part) => part.isNotEmpty);
    final tail = parts.isEmpty ? 'download' : parts.last;
    return (tail == 'download' || tail == 'download-all') ? 'download' : tail;
  }

  Map<String, dynamic> _decode(http.Response response, String path) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        _errorMessage(response, path),
        statusCode: response.statusCode,
      );
    }

    if (response.body.isEmpty) {
      return const {};
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const ApiException('Unexpected JSON payload.');
    }

    return Map<String, dynamic>.from(decoded);
  }
}

class _ProgressMultipartRequest extends http.MultipartRequest {
  _ProgressMultipartRequest(super.method, super.url, {this.onProgress});

  final void Function(int sent, int total)? onProgress;

  @override
  http.ByteStream finalize() {
    final stream = super.finalize();
    if (onProgress == null) {
      return stream;
    }
    final total = contentLength;
    var sent = 0;
    return http.ByteStream(
      stream.transform(
        StreamTransformer<List<int>, List<int>>.fromHandlers(
          handleData: (chunk, sink) {
            sent += chunk.length;
            onProgress!(sent, total);
            sink.add(chunk);
          },
        ),
      ),
    );
  }
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
