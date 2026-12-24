import '../utils/api_json.dart';

/// Single property owner profile returned by `get_owner_info.php`.
///
/// The admin panel (`property-owner-details.php`) keeps exactly one owner
/// record, so every tenant sees the same details.
class OwnerInfo {
  final String ownerName;
  final String ownerEmail;
  final String ownerMobile;
  final String ownerUpiId;
  final String ownerUpiMobile;
  final String updatedAt;

  const OwnerInfo({
    required this.ownerName,
    required this.ownerEmail,
    required this.ownerMobile,
    required this.ownerUpiId,
    required this.ownerUpiMobile,
    required this.updatedAt,
  });

  factory OwnerInfo.fromApi(Map<String, dynamic> map) {
    final mobile = pickString(map, ['owner_mobile']).trim();
    final upiMobile = pickString(map, ['owner_upi_mobile']).trim();
    return OwnerInfo(
      ownerName: pickString(map, ['owner_name']).trim(),
      ownerEmail: pickString(map, ['owner_email']).trim(),
      ownerMobile: mobile,
      ownerUpiId: pickString(map, ['owner_upi_id']).trim(),
      ownerUpiMobile: upiMobile.isNotEmpty ? upiMobile : mobile,
      updatedAt: pickString(map, ['updated_at']).trim(),
    );
  }
}
