/// Central API configuration.
///
/// Change [baseUrl] here when moving between environments
/// (development / staging / production).
class ApiConfig {
  ApiConfig._();

  /// Production API server.
  static const String baseUrl = 'https://thinksdigital.in/tenant/api';

  // Auth endpoints
  static const String login = '$baseUrl/tenant-login.php';
  static const String verify = '$baseUrl/tenant-verify.php';
  static const String resend = '$baseUrl/tenant-resend.php';
  static const String logout = '$baseUrl/tenant-logout.php';

  // Tenant endpoints (require an authenticated session)
  static const String profile = '$baseUrl/tenant-profile.php';
  static const String updateProfile = '$baseUrl/tenant-update-profile.php';
  static const String announcements = '$baseUrl/tenant-announcements.php';
  static const String issues = '$baseUrl/tenant-issues.php';

  // Multipart field names used by tenant-update-profile.php.
  // If the backend expects different names, change them here.
  static const String fieldDocumentType = 'document_type';
  static const String fieldDocumentFile = 'document';
  static const String fieldSelfieFile = 'selfie';

  /// Network timeout for every request.
  static const Duration timeout = Duration(seconds: 30);

  /// Timeout for multipart uploads (profile verification images).
  /// Two photos take much longer than a normal request on mobile data.
  static const Duration uploadTimeout = Duration(seconds: 120);
}
