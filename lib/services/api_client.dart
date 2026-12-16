import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'session_manager.dart';

/// Thrown for any failed API call. [message] is safe to show to the user.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  /// True when the server rejected the request because the tenant is not
  /// (or no longer) logged in.
  bool get isAuthError =>
      statusCode == 401 || message.toLowerCase().contains('authentication');

  @override
  String toString() => message;
}

/// Thin wrapper around the tenant PHP API.
///
/// The API accepts `application/x-www-form-urlencoded` (or multipart for
/// file uploads) bodies and answers with JSON shaped like:
///   { "success": true|false, "message": "...", "data": ... }
class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  final http.Client _client = http.Client();

  Future<Map<String, String>> _headers() async {
    final headers = <String, String>{'Accept': 'application/json'};

    final cookie = await SessionManager.getCookie();
    if (cookie != null && cookie.isNotEmpty) {
      headers['Cookie'] = cookie;
    }
    final token = await SessionManager.getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Runs [send] and retries once after a short pause when the connection
  /// itself fails (flaky network, server restarting, DNS hiccup, ...).
  /// Logical API errors (404/422/401 with a JSON body) are never retried.
  ///
  /// [retry] is disabled for uploads: re-sending a large multipart body
  /// while the first attempt is still in flight makes both attempts time
  /// out ("Unable to reach the server") even when the network is fine.
  Future<http.Response> _sendWithRetry(
    Future<http.Response> Function() send, {
    Duration? timeout,
    bool retry = true,
    String timeoutMessage =
        'Server did not respond. Please check your connection and try again.',
    String connectionMessage =
        'Unable to reach the server. Please check your internet connection and try again.',
  }) async {
    final requestTimeout = timeout ?? ApiConfig.timeout;
    final maxAttempts = retry ? 2 : 1;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await send().timeout(requestTimeout);
      } on TimeoutException {
        debugPrint('API timeout (attempt $attempt/$maxAttempts)');
        if (attempt == maxAttempts) {
          throw ApiException(timeoutMessage);
        }
      } catch (e) {
        debugPrint('API connection error (attempt $attempt/$maxAttempts): $e');
        if (attempt == maxAttempts) {
          throw ApiException(connectionMessage);
        }
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    throw ApiException(connectionMessage);
  }

  /// POSTs [body] to [url] and returns the decoded JSON response.
  ///
  /// Automatically stores/reuses the session cookie (and a bearer token
  /// if the API ever returns one), so authenticated endpoints work
  /// after a successful OTP verification.
  Future<Map<String, dynamic>> post(
    String url, [
    Map<String, String> body = const {},
  ]) async {
    final headers = await _headers();

    // Session id travels as a form field: browsers strip the Cookie header
    // on cross-origin web requests, so cookies alone break auth on web.
    final requestBody = {
      ...body,
      'session_id': await SessionManager.getSessionId(),
    };

    final response = await _sendWithRetry(
      () => _client.post(Uri.parse(url), headers: headers, body: requestBody),
    );

    return _handleResponse(response);
  }

  /// GETs [url] and returns the decoded JSON response.
  ///
  /// GET requests carry no body, so the session id travels as a
  /// `session_id` query parameter (required on web, where the browser
  /// strips the Cookie header on cross-origin requests).
  Future<Map<String, dynamic>> get(String url) async {
    final headers = await _headers();
    final uri = Uri.parse(url).replace(
      queryParameters: {
        ...Uri.parse(url).queryParameters,
        'session_id': await SessionManager.getSessionId(),
      },
    );

    final response = await _sendWithRetry(
      () => _client.get(uri, headers: headers),
    );

    return _handleResponse(response);
  }

  /// POSTs a multipart request with [fields] and file uploads.
  ///
  /// [files] maps the API field name to a local file path, e.g.
  /// `{'selfie': '/path/selfie.jpg'}`.
  Future<Map<String, dynamic>> postMultipart(
    String url, {
    Map<String, String> fields = const {},
    Map<String, String> files = const {},
  }) async {
    final headers = await _headers();
    final sessionId = await SessionManager.getSessionId();

    final response = await _sendWithRetry(
      () async {
        final request = http.MultipartRequest('POST', Uri.parse(url))
          ..headers.addAll(headers)
          ..fields.addAll({
            ...fields,
            'session_id': sessionId,
          });
        for (final entry in files.entries) {
          request.files.add(
            await http.MultipartFile.fromPath(entry.key, entry.value),
          );
        }

        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      },
      // Uploads get a longer budget and are NOT retried automatically:
      // a second attempt while the first is still uploading would
      // exhaust the connection and always end in a timeout error.
      timeout: ApiConfig.uploadTimeout,
      retry: false,
      timeoutMessage:
          'Upload is taking too long. Please check your connection and try again.',
      connectionMessage:
          'Upload was interrupted - the connection closed before it finished. '
          'Please try again.',
    );

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> _handleResponse(http.Response response) async {
    // Keep the session cookie (if the server refreshed it).
    final setCookie = response.headers['set-cookie'];
    if (setCookie != null && setCookie.isNotEmpty) {
      await SessionManager.saveCookie(setCookie.split(';').first.trim());
    }

    Map<String, dynamic> json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(
        'Unexpected server response (${response.statusCode}). Please try again.',
      );
    }

    // Store a token if the API returns one inside `data`.
    final data = json['data'];
    if (data is Map<String, dynamic>) {
      final token = data['token'] ?? data['access_token'];
      if (token is String && token.isNotEmpty) {
        await SessionManager.saveToken(token);
      }
      // The server regenerates the session id at login (and hides the
      // cookie on web), so it hands the new id back in the payload.
      final sessionId = data['session_id'];
      if (sessionId is String && sessionId.isNotEmpty) {
        await SessionManager.saveSessionId(sessionId);
      }
    }

    if (json['success'] != true) {
      throw ApiException(
        (json['message'] ?? 'Something went wrong.').toString(),
        statusCode: response.statusCode,
      );
    }

    return json;
  }
}
