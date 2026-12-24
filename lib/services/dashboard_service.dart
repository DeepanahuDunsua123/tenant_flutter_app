import '../config/api_config.dart';
import '../models/move_out_model.dart';
import '../models/payment_model.dart';
import '../utils/api_json.dart';
import 'api_client.dart';
import 'move_out_service.dart';
import 'payment_service.dart';

/// Latest electricity meter reading shown on the dashboard.
class DashboardElectricity {
  final String? month;
  final double previousReading;
  final double currentReading;
  final double unitsConsumed;
  final double rate;
  final double amount;
  final String? meterImageUrl;
  final double currentBillAmount;

  const DashboardElectricity({
    this.month,
    required this.previousReading,
    required this.currentReading,
    required this.unitsConsumed,
    required this.rate,
    required this.amount,
    this.meterImageUrl,
    required this.currentBillAmount,
  });

  double get calculatedUnits {
    final difference = currentReading - previousReading;
    return difference > 0 ? difference : 0;
  }

  double get displayedUnits =>
      unitsConsumed > 0 ? unitsConsumed : calculatedUnits;
}

String? validateCurrentMeterReading(String? value, double previousReading) {
  final reading = double.tryParse(value?.trim() ?? '');
  if (reading == null || !reading.isFinite) {
    return 'Enter a valid meter reading.';
  }
  if (reading < 0 || reading > 99999999.99) {
    return 'Reading must be between 0 and 99,999,999.99 kWh.';
  }
  if ((reading * 100 - (reading * 100).round()).abs() > 0.000001) {
    return 'Enter no more than two decimal places.';
  }
  if (reading < previousReading) {
    return 'Current reading cannot be lower than the previous reading.';
  }
  return null;
}

String? resolveDashboardMeterImageUrl(
  Map<String, dynamic> latest, {
  String baseUrl = ApiConfig.baseUrl,
}) {
  // Try multiple possible key names for the full URL
  final serverUrl = pickString(latest, [
    'meter_image_url',
    'meter_image_url_full',
    'meter_image_url_absolute',
    'image_url',
    'meter_image_absolute',
  ]).trim();
  final parsedServerUrl = Uri.tryParse(serverUrl);
  if (parsedServerUrl != null &&
      (parsedServerUrl.scheme == 'http' || parsedServerUrl.scheme == 'https')) {
    return serverUrl;
  }

  // Try multiple possible key names for a stored path/filename
  final storedPath = pickString(latest, [
    'meter_image',
    'meter_image_path',
    'image_path',
    'image_filename',
    'photo_path',
    'meter_photo',
  ]).trim();
  final imagePath = storedPath.isNotEmpty ? storedPath : serverUrl;
  if (imagePath.isEmpty) return null;

  final normalizedPath = imagePath.replaceAll('\\', '/');
  // If it's already an absolute URL, return as-is
  final parsedPath = Uri.tryParse(normalizedPath);
  if (parsedPath != null &&
      (parsedPath.scheme == 'http' || parsedPath.scheme == 'https')) {
    return normalizedPath;
  }

  // Build a relative path under the tenant assets directory
  // If the path already contains '/', treat it as a relative path within the assets
  final relativePath = normalizedPath.contains('/')
      ? normalizedPath
      : 'assets/images/meter/$normalizedPath';
  final resolved = Uri.parse(baseUrl).resolve(relativePath);
  // Return the resolved URL, or null if it resolves to an invalid origin
  if (resolved.scheme == 'http' || resolved.scheme == 'https') {
    return resolved.toString();
  }
  // Fallback: return the relative path as-is for the UI to handle
  return relativePath;
}

/// Everything returned by `GET tenant-dashboard.php`.
class DashboardData {
  final String tenantName;
  final String tenantEmail;
  final String tenantPhone;
  final String tenantAddress;
  final String emergencyContact;
  final String verifyStatus;
  final bool isVerified;
  final String? profileImageUrl;

  final String buildingName;
  final String roomLabel;
  final String roomNumber;
  final String propertyAddress;
  final bool hasProperty;

  final String leasePeriodLabel;
  final String leaseStatus;
  final String leaseStatusLabel;
  final double monthlyRent;
  final double securityDeposit;
  final DateTime? moveInDate;
  final DateTime? leaseEndDate;

  final PaymentRecord? currentBill;
  final DashboardElectricity? electricity;
  final List<PaymentRecord> recentPayments;
  final Map<String, dynamic> paymentSummary;
  final double totalPaid;
  final double outstanding;
  final MoveOutRequest? moveOut;
  final int unreadCount;
  final int openIssues;
  final int totalIssues;

  const DashboardData({
    required this.tenantName,
    required this.tenantEmail,
    required this.tenantPhone,
    this.tenantAddress = '',
    required this.emergencyContact,
    this.verifyStatus = 'pending',
    this.isVerified = false,
    this.profileImageUrl,
    required this.buildingName,
    required this.roomLabel,
    required this.roomNumber,
    required this.propertyAddress,
    required this.hasProperty,
    required this.leasePeriodLabel,
    required this.leaseStatus,
    required this.leaseStatusLabel,
    required this.monthlyRent,
    required this.securityDeposit,
    this.moveInDate,
    this.leaseEndDate,
    this.currentBill,
    this.electricity,
    required this.recentPayments,
    required this.paymentSummary,
    required this.totalPaid,
    required this.outstanding,
    this.moveOut,
    required this.unreadCount,
    required this.openIssues,
    required this.totalIssues,
  });
}

/// Loads dashboard data and updates the active room's latest meter reading.
class DashboardService {
  DashboardService._();

  static final DashboardService instance = DashboardService._();

  Future<DashboardElectricity> updateCurrentReading(
    double currentReading,
  ) async {
    final response = await ApiClient.instance.post(ApiConfig.dashboard, {
      'action': 'update_electricity_reading',
      'current_reading': currentReading.toStringAsFixed(2),
    });
    final data = _asMap(response['data']);
    final electricity = _parseElectricity(_asMap(data['electricity']));
    if (electricity == null) {
      throw const ApiException(
        'Server did not return the updated meter reading. Please refresh.',
      );
    }
    return electricity;
  }

  Future<DashboardData> fetchDashboard() async {
    final json = await ApiClient.instance.get(ApiConfig.dashboard);
    final data = json['data'];
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};

    final tenant = _asMap(map['tenant']);
    final property = _asMap(map['property']);
    final lease = _asMap(map['lease']);
    final summary = _asMap(map['payment_summary']);
    final issues = _asMap(map['issues']);
    final notifications = _asMap(map['notifications']);

    PaymentRecord? parsePayment(dynamic raw) {
      if (raw is Map<String, dynamic>) return paymentRecordFromApi(raw);
      if (raw is Map) return paymentRecordFromApi(raw.cast<String, dynamic>());
      return null;
    }

    MoveOutRequest? parseMoveOut(dynamic raw) {
      if (raw is Map<String, dynamic>) return moveOutRequestFromApi(raw);
      if (raw is Map) return moveOutRequestFromApi(raw.cast<String, dynamic>());
      return null;
    }

    final recentPayments = <PaymentRecord>[];
    final rawRecent = map['recent_payments'];
    if (rawRecent is List) {
      for (final raw in rawRecent) {
        final record = parsePayment(raw);
        if (record != null) recentPayments.add(record);
      }
    }

    final electricity = _parseElectricity(_asMap(map['electricity']));

    final roomLabel = pickString(property, ['room_label', 'room_name']);
    final roomNumber = pickString(property, ['room_number']);
    final room = roomLabel.isNotEmpty
        ? roomLabel
        : (roomNumber.isNotEmpty ? 'Room $roomNumber' : '-');
    final buildingName = pickString(
      property,
      ['building_name', 'building', 'room_building'],
      fallback: pickString(map, ['building_name', 'building', 'room_building']),
    );
    final propertyAddress = pickString(
      property,
      ['building_address', 'property_address', 'address'],
      fallback: pickString(map, [
        'building_address',
        'property_address',
        'address',
      ], fallback: buildingName.isNotEmpty ? buildingName : '-'),
    );
    final hasProperty =
        property.isNotEmpty || buildingName.isNotEmpty || room != '-';

    return DashboardData(
      tenantName: pickString(tenant, ['name'], fallback: 'Tenant'),
      tenantEmail: pickString(tenant, ['email']),
      tenantPhone: pickString(tenant, ['phone']),
      tenantAddress: pickString(tenant, ['address']),
      emergencyContact: pickString(tenant, ['emergency_contact']),
      verifyStatus: pickString(tenant, ['verify_status'], fallback: 'pending'),
      isVerified: pickBool(tenant, ['is_verified']),
      profileImageUrl: _nullableString(tenant, ['profile_image']),
      buildingName: buildingName.isNotEmpty ? buildingName : '-',
      roomLabel: room,
      roomNumber: roomNumber,
      propertyAddress: propertyAddress,
      hasProperty: hasProperty,
      leasePeriodLabel: pickString(lease, [
        'lease_period_label',
      ], fallback: '-'),
      leaseStatus: pickString(map, ['lease_status'], fallback: 'active'),
      leaseStatusLabel: pickString(map, [
        'lease_status_label',
      ], fallback: 'Active'),
      monthlyRent: pickDouble(lease, ['monthly_rent']) ?? 0,
      securityDeposit: pickDouble(lease, ['security_deposit']) ?? 0,
      moveInDate: pickDateTime(lease, ['move_in_date']),
      leaseEndDate:
          pickDateTime(lease, ['lease_end_date']) ??
          pickDateTime(lease, ['move_out_date']),
      currentBill: parsePayment(map['current_bill']),
      electricity: electricity,
      recentPayments: recentPayments,
      paymentSummary: summary,
      totalPaid: pickDouble(summary, ['total_paid']) ?? 0,
      outstanding: pickDouble(summary, ['outstanding']) ?? 0,
      moveOut: parseMoveOut(map['move_out']),
      unreadCount: pickInt(notifications, ['unread_count']) ?? 0,
      openIssues: pickInt(issues, ['open_count']) ?? 0,
      totalIssues: pickInt(issues, ['total']) ?? 0,
    );
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.cast<String, dynamic>();
    return const <String, dynamic>{};
  }

  DashboardElectricity? _parseElectricity(Map<String, dynamic> map) {
    final latest = _asMap(map['latest']);
    if (latest.isEmpty) return null;
    // Read previous and current readings — try multiple possible key names
    final prev =
        pickDouble(latest, [
          'previous_reading',
          'prev_reading',
          'previous',
          'prev',
        ]) ??
        0;
    final curr =
        pickDouble(latest, [
          'current_reading',
          'curr_reading',
          'current',
          'curr',
        ]) ??
        0;
    // Read units consumed from the latest object, fallback to API-level key
    final consumed =
        pickDouble(latest, ['units_consumed', 'units', 'consumed']) ?? 0;
    // Also check the top-level dashboard map for units_consumed
    final consumedTop = pickDouble(map, ['units_consumed']) ?? 0;
    final effectiveConsumed = consumed > 0 ? consumed : consumedTop;
    return DashboardElectricity(
      month: _nullableString(latest, ['month']),
      previousReading: prev,
      currentReading: curr,
      unitsConsumed: effectiveConsumed,
      rate: pickDouble(latest, ['rate']) ?? 0,
      amount: pickDouble(latest, ['amount']) ?? 0,
      meterImageUrl:
          resolveDashboardMeterImageUrl(latest) ??
          resolveDashboardMeterImageUrl(map),
      currentBillAmount:
          pickDouble(map, ['current_bill_amount']) ??
          pickDouble(latest, ['amount']) ??
          0,
    );
  }

  String? _nullableString(Map<String, dynamic> map, List<String> keys) {
    final value = pickString(map, keys);
    return value.isEmpty ? null : value;
  }
}
