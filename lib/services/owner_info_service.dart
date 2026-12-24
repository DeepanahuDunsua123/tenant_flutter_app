import '../config/api_config.dart';
import '../utils/api_json.dart';
import 'api_client.dart';

/// Property owner details + support page links configured by the admin from
/// `property-owner-details.php` and returned by `api/get_owner_info.php`.
///
/// Any field can be `null` when it was left empty in the admin panel.
class OwnerInfo {
  final String? ownerName;
  final String? ownerEmail;
  final String? ownerMobile;
  final String? faqUrl;
  final String? termsUrl;
  final String? privacyUrl;

  const OwnerInfo({
    this.ownerName,
    this.ownerEmail,
    this.ownerMobile,
    this.faqUrl,
    this.termsUrl,
    this.privacyUrl,
  });

  static const OwnerInfo empty = OwnerInfo();

  factory OwnerInfo.fromApi(Map<String, dynamic> data) {
    final owner = data['owner'];
    if (owner is! Map) return empty;
    final map = owner.cast<String, dynamic>();

    String? readValue(String key) {
      final value = pickString(map, [key]).trim();
      return value.isEmpty ? null : value;
    }

    return OwnerInfo(
      ownerName: readValue('owner_name'),
      ownerEmail: readValue('owner_email'),
      ownerMobile: readValue('owner_mobile'),
      faqUrl: readValue('faq_url'),
      termsUrl: readValue('terms_url'),
      privacyUrl: readValue('privacy_url'),
    );
  }
}

/// Reads the property owner links from `get_owner_info.php`.
class OwnerInfoService {
  OwnerInfoService._();

  static final OwnerInfoService instance = OwnerInfoService._();

  Future<OwnerInfo> fetchOwnerInfo() async {
    final json = await ApiClient.instance.get(ApiConfig.ownerInfo);
    final data = json['data'];
    if (data is Map<String, dynamic>) {
      return OwnerInfo.fromApi(data);
    }
    return OwnerInfo.empty;
  }
}
