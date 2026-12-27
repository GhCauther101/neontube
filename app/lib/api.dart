import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class Api {
  Api(this.baseUrl);

  final String baseUrl;

  /// The Android emulator reaches the host computer through 10.0.2.2.
  static String defaultUrl() => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8000'
      : 'http://localhost:8000';

  Future<VideoPage> search(String query, {String? cursor}) async =>
      VideoPage.fromJson(await _get('/api/search', {'q': query, 'cursor': ?cursor}));

  Future<VideoPage> channel(String id, {String? cursor}) async =>
      VideoPage.fromJson(await _get('/api/channel', {'id': id, 'cursor': ?cursor}));

  Future<String> description(String videoId) async =>
      (await _get('/api/videos/$videoId'))['description'] as String;

  Future<DownloadStatus> downloadStatus(String id) async =>
      DownloadStatus.fromJson(await _get('/api/downloads/$id'));

  Future<DownloadStatus> startDownload(String id) async =>
      DownloadStatus.fromJson(await _send('POST', '/api/downloads/$id'));

  Future<DownloadStatus> deleteDownload(String id) async =>
      DownloadStatus.fromJson(await _send('DELETE', '/api/downloads/$id'));

  String fileUrl(String id, {bool download = false}) =>
      '$baseUrl/api/downloads/$id/file${download ? '?download=true' : ''}';

  Future<Map<String, dynamic>> _get(String path, [Map<String, String>? query]) =>
      _send('GET', path, query);

  Future<Map<String, dynamic>> _send(String method, String path, [Map<String, String>? query]) async {
    try {
      final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
      final request = http.Request(method, uri);
      // The server requires this header for anything that changes its files.
      if (method != 'GET') request.headers['X-NeonTube'] = '1';
      final response = await http.Response.fromStream(
          await request.send().timeout(const Duration(seconds: 45)));
      final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (response.statusCode >= 300) {
        throw ApiException('${body['detail'] ?? 'Server error ${response.statusCode}'}');
      }
      return body;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Cannot reach the server at $baseUrl');
    }
  }
}
