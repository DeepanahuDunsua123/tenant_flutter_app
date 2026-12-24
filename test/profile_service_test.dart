import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_flutter_application/services/profile_service.dart';

void main() {
  test('stored tenant upload paths resolve from the tenant app root', () {
    expect(
      resolveTenantProfileImageUrl(
        'uploads/tenants/selfie_1_20261209123841_ead5f813.jpg',
      ),
      'https://thinksdigital.in/tenant/uploads/tenants/'
      'selfie_1_20261209123841_ead5f813.jpg',
    );
  });

  test('profile uses stored selfie path when API URL is absent', () {
    const profile = TenantProfile({
      'tenant': {'selfie_image': 'uploads/tenants/selfie.jpg'},
    });

    expect(
      profile.selfieImageUrl,
      'https://thinksdigital.in/tenant/uploads/tenants/selfie.jpg',
    );
  });

  test('empty and unsupported image paths are ignored', () {
    expect(resolveTenantProfileImageUrl('  '), isNull);
    expect(resolveTenantProfileImageUrl('file:///selfie.jpg'), isNull);
  });
}
