import '../config/api_config.dart';
import 'api_client.dart';
import 'session_manager.dart';

/// Tenant authentication against the real API.
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  /// Requests a login OTP for [email].
  Future<void> sendOtp(String email) async {
    await ApiClient.instance.post(ApiConfig.login, {'email': email});
    await SessionManager.saveEmail(email);
  }

  /// Re-sends the login OTP for [email].
  Future<void> resendOtp(String email) async {
    await ApiClient.instance.post(ApiConfig.resend, {'email': email});
  }

  /// Verifies the 6-digit [otp]. On success the session is stored and the
  /// verify payload is returned (`tenant`, `requires_verification`,
  /// `session_id`) so the caller can route immediately — without an extra
  /// profile request that could fail and bounce the tenant to login.
  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final json = await ApiClient.instance.post(
      ApiConfig.verify,
      {'email': email, 'otp': otp},
    );
    await SessionManager.setLoggedIn(true);
    final data = json['data'];
    return data is Map<String, dynamic> ? data : const {};
  }

  /// Ends the session on the server and clears it locally.
  Future<void> logout() async {
    try {
      await ApiClient.instance.post(ApiConfig.logout);
    } catch (_) {
      // Even if the server call fails, clear the local session.
    } finally {
      await SessionManager.clear();
    }
  }
}
