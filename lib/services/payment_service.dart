import '../config/api_config.dart';
import '../models/owner_info.dart';
import '../models/payment_model.dart';
import '../utils/api_json.dart';
import '../utils/image_compressor.dart';
import 'api_client.dart';

/// Maps the API `status` key to the Dart [PaymentStatus].
PaymentStatus paymentStatusFromApi(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'pending_verification':
      return PaymentStatus.pendingVerification;
    case 'rent_paid':
      return PaymentStatus.rentPaid;
    case 'rejected':
      return PaymentStatus.rejected;
    case 'resubmission_required':
      return PaymentStatus.resubmissionRequired;
    case 'rent_due':
    default:
      return PaymentStatus.rentDue;
  }
}

/// Maps the API `method` value to the Dart [PaymentMethod].
PaymentMethod? paymentMethodFromApi(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'cash':
      return PaymentMethod.cash;
    case 'online':
      return PaymentMethod.online;
    default:
      return null;
  }
}

/// Builds a [PaymentRecord] from a `tenantPaymentRecord()` API payload.
PaymentRecord paymentRecordFromApi(Map<String, dynamic> map) {
  final month = pickString(map, ['month']);
  final dueDate = pickDateTime(map, ['due_date']) ??
      (month.isNotEmpty
          ? DateTime.tryParse('$month-01')
          : null) ??
      DateTime.now();

  var year = pickString(map, ['year']);
  if (year.isEmpty) year = dueDate.year.toString();

  var monthLabel = pickString(map, ['month_label']);
  if (monthLabel.isEmpty) monthLabel = _monthName(dueDate.month);

  final methodRaw = pickString(map, ['method']);
  final statusRaw = pickString(map, ['status'], fallback: 'rent_due');

  final room = pickString(map, ['room_label', 'room_name']);
  final roomNumber = pickString(map, ['room_number']);

  final readingRaw = map['electricity_reading'];
  final ElectricityReading? electricityReading = readingRaw is Map
      ? ElectricityReading.fromApi(readingRaw.cast<String, dynamic>())
      : null;

  return PaymentRecord(
    billId: pickInt(map, ['bill_id', 'id']),
    month: month.isEmpty ? null : month,
    monthLabel: monthLabel,
    year: year,
    amountDue: pickDouble(map, ['amount_due', 'total']) ?? 0,
    dueDate: dueDate,
    status: paymentStatusFromApi(statusRaw),
    method: paymentMethodFromApi(methodRaw),
    paidAmount: pickDouble(map, ['paid_amount']),
    remainingDue: pickDouble(map, ['remaining_due']),
    paymentDate: pickDateTime(map, ['payment_date']),
    referenceNumber: _nullableString(map, ['reference_number']),
    proofPath: _nullableString(map, ['proof_path']),
    proofUrl: _nullableString(map, ['proof_url']),
    note: _nullableString(map, ['note']),
    submittedAt: pickDateTime(map, ['submitted_at']),
    verificationDate: pickDateTime(map, ['verification_date']),
    rejectionReason: _nullableString(map, ['rejection_reason']),
    resubmissionReason: _nullableString(map, ['resubmission_reason']),
    receiptNumber: _nullableString(map, ['receipt_number']),
    tenantName: _nullableString(map, ['tenant_name']),
    roomName: room.isNotEmpty
        ? room
        : (roomNumber.isNotEmpty ? 'Room $roomNumber' : null),
    ownerName: _nullableString(map, ['owner_name']),
    ownerMobile: _nullableString(map, ['owner_mobile']),
    ownerUpiId: _nullableString(map, ['owner_upi_id']),
    rent: pickDouble(map, ['rent']),
    electricity: pickDouble(map, ['electricity']),
    maintenance: pickDouble(map, ['maintenance']),
    otherDues: pickDouble(map, ['other_dues']),
    total: pickDouble(map, ['total']),
    electricityReading: electricityReading,
  );
}

String? _nullableString(Map<String, dynamic> map, List<String> keys) {
  final value = pickString(map, keys);
  return value.isEmpty ? null : value;
}

String _monthName(int month) {
  const names = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  if (month < 1 || month > 12) return '';
  return names[month - 1];
}

/// Rent ledger returned by `GET tenant-payments.php`.
class PaymentLedger {
  final Map<String, dynamic> summary;
  final PaymentRecord? current;
  final List<PaymentRecord> payments;

  const PaymentLedger({
    required this.summary,
    required this.current,
    required this.payments,
  });

  double get totalPaid => pickDouble(summary, ['total_paid']) ?? 0;
  double get outstanding => pickDouble(summary, ['outstanding']) ?? 0;
  double get totalDue => pickDouble(summary, ['total_due']) ?? 0;

  List<PaymentRecord> get paidPayments => payments
      .where((record) => record.status == PaymentStatus.rentPaid)
      .toList();
}

/// Reads bills and submits rent payments via `tenant-payments.php`.
class PaymentService {
  PaymentService._();

  static final PaymentService instance = PaymentService._();

  /// Fetches the property owner profile (`get_owner_info.php`).
  ///
  /// Returns `null` when the owner details have not been configured yet.
  Future<OwnerInfo?> fetchOwnerInfo() async {
    final json = await ApiClient.instance.get(ApiConfig.ownerInfo);
    final data = json['data'];
    if (data is! Map<String, dynamic>) return null;
    if (!pickBool(data, ['configured'])) return null;
    final owner = data['owner'];
    if (owner is! Map<String, dynamic>) return null;
    return OwnerInfo.fromApi(owner);
  }

  /// Fetches the full rent ledger (newest month first).
  Future<PaymentLedger> fetchLedger({String? status}) async {
    final url = status == null || status.isEmpty
        ? ApiConfig.payments
        : '${ApiConfig.payments}?status=$status';
    final json = await ApiClient.instance.get(url);
    final data = json['data'];
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};

    final currentRaw = map['current'];
    final paymentsRaw = map['payments'];

    return PaymentLedger(
      summary: map['summary'] is Map<String, dynamic>
          ? map['summary'] as Map<String, dynamic>
          : const <String, dynamic>{},
      current: currentRaw is Map<String, dynamic>
          ? paymentRecordFromApi(currentRaw)
          : null,
      payments: paymentsRaw is List
          ? paymentsRaw
                .whereType<Map>()
                .map((e) => paymentRecordFromApi(e.cast<String, dynamic>()))
                .toList()
          : const [],
    );
  }

  /// Fetches a single bill with its submission history.
  Future<PaymentRecord> fetchBill(int billId) async {
    final json = await ApiClient.instance.get('${ApiConfig.payments}?id=$billId');
    final data = json['data'];
    if (data is Map<String, dynamic>) {
      final payment = data['payment'];
      if (payment is Map<String, dynamic>) {
        return paymentRecordFromApi(payment);
      }
    }
    throw const ApiException('Could not load the bill details.');
  }

  /// Submits a cash or online payment for owner verification.
  ///
  /// [proofPath] is a local file path (required for online payments). Returns
  /// the updated bill record as returned by the server.
  Future<PaymentRecord> submitPayment({
    required int billId,
    required PaymentMethod method,
    required double amount,
    required DateTime paymentDate,
    String? referenceNumber,
    String? note,
    String? proofPath,
  }) async {
    final fields = <String, String>{
      'bill_id': '$billId',
      'method': method.name,
      'amount': amount.toStringAsFixed(2),
      'payment_date': _dateOnly(paymentDate),
    };
    final ref = referenceNumber?.trim() ?? '';
    if (ref.isNotEmpty) fields['reference_number'] = ref;
    final noteText = note?.trim() ?? '';
    if (noteText.isNotEmpty) fields['note'] = noteText;

    Map<String, dynamic> json;
    if (proofPath != null && proofPath.trim().isNotEmpty) {
      // Compress the screenshot before uploading: the server closes the
      // connection mid-upload for large request bodies ("Upload was
      // interrupted - the connection closed before it finished").
      final compressedProof = await compressImageToFit(proofPath);
      json = await ApiClient.instance.postMultipart(
        ApiConfig.payments,
        fields: fields,
        files: {'proof': compressedProof},
      );
    } else {
      json = await ApiClient.instance.post(ApiConfig.payments, fields);
    }

    final data = json['data'];
    if (data is Map<String, dynamic>) {
      final payment = data['payment'];
      if (payment is Map<String, dynamic>) {
        return paymentRecordFromApi(payment);
      }
    }
    throw const ApiException(
      'Payment was submitted, but the updated bill could not be loaded.',
    );
  }

  String _dateOnly(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }
}
