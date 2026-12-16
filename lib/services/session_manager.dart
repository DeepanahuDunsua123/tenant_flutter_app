import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists the authenticated session (cookie and/or bearer token)
/// between app launches.
class SessionManager {
  SessionManager._();

  static const String _cookieKey = 'api_session_cookie';
  static const String _tokenKey = 'api_auth_token';
  static const String _emailKey = 'api_tenant_email';
  static const String _sessionIdKey = 'api_session_id';
  static const String _loggedInKey = 'api_logged_in';

  static final Random _random = Random.secure();

  static Future<SharedPreferences> get _prefs =>
      SharedPreferences.getInstance();

  static Future<void> saveCookie(String cookie) async {
    final prefs = await _prefs;
    await prefs.setString(_cookieKey, cookie);
  }

  static Future<String?> getCookie() async {
    final prefs = await _prefs;
    return prefs.getString(_cookieKey);
  }

  static Future<void> saveToken(String token) async {
    final prefs = await _prefs;
    await prefs.setString(_tokenKey, token);
  }

  static Future<String?> getToken() async {
    final prefs = await _prefs;
    return prefs.getString(_tokenKey);
  }

  static Future<void> saveEmail(String email) async {
    final prefs = await _prefs;
    await prefs.setString(_emailKey, email);
  }

  static Future<String?> getEmail() async {
    final prefs = await _prefs;
    return prefs.getString(_emailKey);
  }

  /// Application-generated PHP session id, sent as a `session_id` form
  /// field on every request.
  ///
  /// Browsers strip the `Cookie` header from cross-origin web requests, so
  /// the web build cannot rely on cookies for the PHP session. The server
  /// reads this field (see the CORS/session snippet in the docs) and uses
  /// it as the session id, which makes auth work on web and mobile alike.
  static Future<String> getSessionId() async {
    final prefs = await _prefs;
    var sessionId = prefs.getString(_sessionIdKey);
    if (sessionId == null || sessionId.isEmpty) {
      sessionId =
          't${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
          '${_random.nextInt(0x7fffffff).toRadixString(36)}';
      await prefs.setString(_sessionIdKey, sessionId);
    }
    return sessionId;
  }

  /// Stores the session id handed back by the server after login.
  /// Overwrites the locally generated placeholder (the server may
  /// regenerate the id at login via `session_regenerate_id()`).
  static Future<void> saveSessionId(String sessionId) async {
    final prefs = await _prefs;
    await prefs.setString(_sessionIdKey, sessionId);
  }

  /// Marks the session as authenticated (set after a successful OTP
  /// verification). Used by [hasSession] so the web build - where the
  /// browser hides the session cookie - can still auto-login on restart.
  static Future<void> setLoggedIn(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_loggedInKey, value);
  }

  static Future<bool> isLoggedIn() async {
    final prefs = await _prefs;
    return prefs.getBool(_loggedInKey) ?? false;
  }

  /// Whether a session (cookie or token) is stored on this device.
  static Future<bool> hasSession() async {
    if (await isLoggedIn()) return true;
    final cookie = await getCookie();
    final token = await getToken();
    return (cookie != null && cookie.isNotEmpty) ||
        (token != null && token.isNotEmpty);
  }

  static Future<void> clear() async {
    final prefs = await _prefs;
    await prefs.remove(_cookieKey);
    await prefs.remove(_tokenKey);
    await prefs.remove(_emailKey);
    await prefs.remove(_loggedInKey);
    await prefs.remove(_sessionIdKey);
  }
}
