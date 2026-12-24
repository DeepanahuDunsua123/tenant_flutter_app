import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_flutter_application/models/owner_info.dart';

void main() {
  test('OwnerInfo.fromApi reads get_owner_info owner payload', () {
    final info = OwnerInfo.fromApi({
      'owner_name': 'Deepanshu',
      'owner_email': 'owner@example.com',
      'owner_mobile': '9522757756',
      'owner_upi_id': 'deepanshu@sbi.com',
      'owner_upi_mobile': '9876543210',
      'updated_at': '2026-12-22 22:38:11',
    });

    expect(info.ownerName, 'Deepanshu');
    expect(info.ownerEmail, 'owner@example.com');
    expect(info.ownerMobile, '9522757756');
    expect(info.ownerUpiId, 'deepanshu@sbi.com');
    expect(info.ownerUpiMobile, '9876543210');
    expect(info.updatedAt, '2026-12-22 22:38:11');
  });

  test('OwnerInfo.fromApi falls back to owner_mobile when UPI mobile is empty',
      () {
    final info = OwnerInfo.fromApi({
      'owner_name': 'Deepanshu',
      'owner_mobile': '9522757756',
      'owner_upi_id': 'deepanshu@sbi.com',
      'owner_upi_mobile': '',
    });

    expect(info.ownerUpiMobile, '9522757756');
  });

  test('OwnerInfo.fromApi handles missing / null fields safely', () {
    final info = OwnerInfo.fromApi({
      'owner_name': 'Deepanshu',
      'owner_email': null,
      'owner_mobile': null,
      'owner_upi_id': null,
      'owner_upi_mobile': null,
    });

    expect(info.ownerName, 'Deepanshu');
    expect(info.ownerEmail, '');
    expect(info.ownerMobile, '');
    expect(info.ownerUpiId, '');
    expect(info.ownerUpiMobile, '');
    expect(info.updatedAt, '');
  });
}
