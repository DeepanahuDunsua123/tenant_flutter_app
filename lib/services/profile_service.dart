import '../config/api_config.dart';
import '../utils/image_compressor.dart';
import 'api_client.dart';
import 'session_manager.dart';

/// Converts an uploaded profile image path into a URL under the tenant app.
String? resolveTenantProfileImageUrl(dynamic value) {
  if (value is! String || value.trim().isEmpty) return null;

  final path = value.trim().replaceAll('\\', '/');
  final parsed = Uri.tryParse(path);
  if (parsed != null && (parsed.scheme == 'http' || parsed.scheme == 'https')) {
    return path;
  }
  if (parsed?.hasScheme ?? false) return null;

  final base = Uri.parse(ApiConfig.baseUrl);
  final appRoot = base.replace(path: '${base.path}/').resolve('../');
  if (path.startsWith('/tenant/')) {
    return base.replace(path: path).toString();
  }
  return appRoot.resolve(path.replaceFirst(RegExp(r'^/+'), '')).toString();
}

/// Tenant profile returned by `tenant-profile.php`.
class TenantProfile {
  final Map<String, dynamic> data;

  const TenantProfile(this.data);

  /// The raw tenant row (`data.tenant`), or the whole payload as fallback.
  Map<String, dynamic> get tenant {
    final value = data['tenant'];
    if (value is Map<String, dynamic>) return value;
    return data;
  }

  /// Whether the tenant has completed ID-proof + selfie verification.
  ///
  /// The API reports this as `requires_verification` (the inverse). When
  /// the flag is missing, fall back to the uploaded files on the tenant.
  bool get isVerified {
    final requires = data['requires_verification'];
    if (requires is bool) return !requires;

    final t = tenant;
    final idProof = t['id_proof_image'];
    final selfie = t['selfie_image'];
    if (idProof is String || selfie is String) {
      return (idProof is String && idProof.isNotEmpty) &&
          (selfie is String && selfie.isNotEmpty);
    }
    return false;
  }

  String? get name {
    final value = tenant['name'];
    if (value is String && value.isNotEmpty) return value;
    return null;
  }

  /// Absolute URL of the selfie uploaded during verification (used as the
  /// tenant's profile image).
  String? get selfieImageUrl {
    final t = tenant;
    return resolveTenantProfileImageUrl(t['selfie_image_url']) ??
        resolveTenantProfileImageUrl(t['profile_image_url']) ??
        resolveTenantProfileImageUrl(t['selfie_image']);
  }
}

/// Reads the authenticated tenant's profile from the API.
class ProfileService {
  ProfileService._();

  static final ProfileService instance = ProfileService._();

  /// Calls `tenant-profile.php` (GET) and parses the profile payload.
  ///
  /// Throws [ApiException] (see [ApiException.isAuthError]) when the
  /// session is missing or expired.
  Future<TenantProfile> fetchProfile() async {
    final json = await ApiClient.instance.get(ApiConfig.profile);
    final data = json['data'];
    if (data is Map<String, dynamic>) {
      return TenantProfile(data);
    }
    return const TenantProfile({});
  }

  /// Updates the logged-in tenant's editable profile fields through
  /// `tenant-update-profile.php` (email is used for OTP login and cannot be
  /// changed here). Returns the refreshed profile payload.
  Future<TenantProfile> updateProfile({
    required String name,
    required String phone,
    String? emergencyContact,
  }) async {
    final json = await ApiClient.instance.post(ApiConfig.updateProfile, {
      'name': name,
      'phone': phone,
      'emergency_contact': emergencyContact?.trim() ?? '',
    });
    final data = json['data'];
    if (data is Map<String, dynamic>) return TenantProfile(data);
    return const TenantProfile({});
  }

  /// Uploads the ID document + selfie to `tenant-profile.php` (POST).
  ///
  /// This is the first-time verification endpoint; the server only accepts
  /// it once per tenant (409 afterwards).
  ///
  /// Both photos are compressed first: the server drops connections for
  /// request bodies over ~1-1.5MB, and the two files travel together.
  Future<void> verifyProfile({
    required String idProofType,
    required String idProofNumber,
    required String idProofImagePath,
    required String selfiePath,
  }) async {
    final idProof = await compressImageToFit(idProofImagePath);
    final selfie = await compressImageToFit(selfiePath);

    await ApiClient.instance.postMultipart(
      ApiConfig.profile,
      fields: {'id_proof_type': idProofType, 'id_proof_number': idProofNumber},
      files: {'id_proof_image': idProof, 'selfie': selfie},
    );
    await SessionManager.setLoggedIn(true);
  }

  /// Decides where a freshly verified tenant should land, using the
  /// `tenant-verify.php` payload directly (no extra request that could
  /// fail and bounce the tenant back to the login screen):
  ///   - `requires_verification: true`  -> `/profile-verification`
  ///   - `requires_verification: false` -> `/dashboard`
  /// When the flag is missing (older server), falls back to [routeAfterAuth].
  Future<String> routeAfterVerify(Map<String, dynamic> verifyData) async {
    final requires = verifyData['requires_verification'];
    if (requires is bool) {
      return requires ? '/profile-verification' : '/dashboard';
    }
    return routeAfterAuth();
  }

  /// Fallback routing right after OTP verification.
  ///
  /// The tenant just logged in successfully, so they are NEVER sent back
  /// to `/login` here — any failure reading the profile means the tenant
  /// should continue to verification (the upload call will report the
  /// real problem if the session is truly broken).
  Future<String> routeAfterAuth() async {
    try {
      final profile = await fetchProfile();
      return profile.isVerified ? '/dashboard' : '/profile-verification';
    } catch (_) {
      return '/profile-verification';
    }
  }

  /// Restores the session on app start.
  ///
  /// Returns the route to open: `/dashboard` or `/profile-verification`
  /// when a stored session is still valid, `null` when there is no session
  /// (or it expired) and the normal onboarding/login flow should run.
  Future<String?> resumeSession() async {
    if (!await SessionManager.hasSession()) return null;
    try {
      final profile = await fetchProfile();
      return profile.isVerified ? '/dashboard' : '/profile-verification';
    } on ApiException catch (e) {
      if (e.isAuthError) {
        await SessionManager.clear();
        return null;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
