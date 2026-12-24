

import '../utils/api_json.dart';

enum PaymentStatus { rentDue, pendingVerification, rentPaid, rejected, resubmissionRequired }

enum PaymentMethod { cash, online }

extension PaymentStatusLabel on PaymentStatus {
  String get label {
    switch (this) {
      case PaymentStatus.rentDue:
        return 'Payment Due';
      case PaymentStatus.pendingVerification:
        return 'Pending Verification';
      case PaymentStatus.rentPaid:
        return 'Rent Paid';
      case PaymentStatus.rejected:
        return 'Payment Rejected';
      case PaymentStatus.resubmissionRequired:
        return 'Resubmission Required';
    }
  }
}

extension PaymentMethodLabel on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.cash:
        return 'Cash Payment';
      case PaymentMethod.online:
        return 'Direct Online Payment';
    }
  }
}

/// Electricity meter reading attached to a bill: previous / current meter
/// reading, units consumed, per-unit rate and calculated electricity amount.
class ElectricityReading {
  final String? month;
  final double previousReading;
  final double currentReading;
  final double unitsConsumed;
  final double rate;
  final double amount;

  const ElectricityReading({
    this.month,
    required this.previousReading,
    required this.currentReading,
    required this.unitsConsumed,
    required this.rate,
    required this.amount,
  });

  factory ElectricityReading.fromApi(Map<String, dynamic> map) {
    final previous = pickDouble(map, ['previous_reading']) ?? 0;
    final current = pickDouble(map, ['current_reading']) ?? 0;
    var units = pickDouble(map, ['units_consumed']) ?? 0;
    if (units <= 0 && current > previous) {
      units = current - previous;
    }
    final rate = pickDouble(map, ['rate']) ?? 0;
    var amount = pickDouble(map, ['amount']) ?? 0;
    if (amount <= 0 && units > 0 && rate > 0) {
      amount = units * rate;
    }
    final month = pickString(map, ['month']);
    return ElectricityReading(
      month: month.isEmpty ? null : month,
      previousReading: previous,
      currentReading: current,
      unitsConsumed: units,
      rate: rate,
      amount: amount,
    );
  }
}

class PaymentRecord {
  /// Backend `bills.id` (needed when submitting a payment).
  final int? billId;

  /// Billing month in `YYYY-MM` format as returned by the API.
  final String? month;
  final String monthLabel;
  final String year;
  final double amountDue;
  final DateTime dueDate;
  final PaymentStatus status;
  final PaymentMethod? method;
  final double? paidAmount;
  final double? remainingDue;
  final DateTime? paymentDate;
  final String? referenceNumber;
  final String? proofPath;
  final String? proofUrl;
  final String? note;
  final DateTime? submittedAt;
  final DateTime? verificationDate;
  final String? rejectionReason;
  final String? resubmissionReason;
  final String? receiptNumber;
  final String? tenantName;
  final String? roomName;
  final String? ownerName;
  final String? ownerMobile;
  final String? ownerUpiId;

  // Bill breakdown (rent + electricity + maintenance + other dues = total)
  final double? rent;
  final double? electricity;
  final double? maintenance;
  final double? otherDues;
  final double? total;
  final ElectricityReading? electricityReading;

  const PaymentRecord({
    this.billId,
    this.month,
    required this.monthLabel,
    required this.year,
    required this.amountDue,
    required this.dueDate,
    required this.status,
    this.method,
    this.paidAmount,
    this.remainingDue,
    this.paymentDate,
    this.referenceNumber,
    this.proofPath,
    this.proofUrl,
    this.note,
    this.submittedAt,
    this.verificationDate,
    this.rejectionReason,
    this.resubmissionReason,
    this.receiptNumber,
    this.tenantName,
    this.roomName,
    this.ownerName,
    this.ownerMobile,
    this.ownerUpiId,
    this.rent,
    this.electricity,
    this.maintenance,
    this.otherDues,
    this.total,
    this.electricityReading,
  });

  PaymentRecord copyWith({
    int? billId,
    String? month,
    String? monthLabel,
    String? year,
    double? amountDue,
    DateTime? dueDate,
    PaymentStatus? status,
    PaymentMethod? method,
    double? paidAmount,
    double? remainingDue,
    DateTime? paymentDate,
    String? referenceNumber,
    String? proofPath,
    String? proofUrl,
    String? note,
    DateTime? submittedAt,
    DateTime? verificationDate,
    String? rejectionReason,
    String? resubmissionReason,
    String? receiptNumber,
    String? tenantName,
    String? roomName,
    String? ownerName,
    String? ownerMobile,
    String? ownerUpiId,
    double? rent,
    double? electricity,
    double? maintenance,
    double? otherDues,
    double? total,
    ElectricityReading? electricityReading,
    bool clearProof = false,
    bool clearMethod = false,
  }) {
    return PaymentRecord(
      billId: billId ?? this.billId,
      month: month ?? this.month,
      monthLabel: monthLabel ?? this.monthLabel,
      year: year ?? this.year,
      amountDue: amountDue ?? this.amountDue,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      method: clearMethod ? null : (method ?? this.method),
      paidAmount: paidAmount ?? this.paidAmount,
      remainingDue: remainingDue ?? this.remainingDue,
      paymentDate: paymentDate ?? this.paymentDate,
      referenceNumber: referenceNumber ?? this.referenceNumber,
      proofPath: clearProof ? null : (proofPath ?? this.proofPath),
      proofUrl: clearProof ? null : (proofUrl ?? this.proofUrl),
      note: note ?? this.note,
      submittedAt: submittedAt ?? this.submittedAt,
      verificationDate: verificationDate ?? this.verificationDate,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      resubmissionReason: resubmissionReason ?? this.resubmissionReason,
      receiptNumber: receiptNumber ?? this.receiptNumber,
      tenantName: tenantName ?? this.tenantName,
      roomName: roomName ?? this.roomName,
      ownerName: ownerName ?? this.ownerName,
      ownerMobile: ownerMobile ?? this.ownerMobile,
      ownerUpiId: ownerUpiId ?? this.ownerUpiId,
      rent: rent ?? this.rent,
      electricity: electricity ?? this.electricity,
      maintenance: maintenance ?? this.maintenance,
      otherDues: otherDues ?? this.otherDues,
      total: total ?? this.total,
      electricityReading: electricityReading ?? this.electricityReading,
    );
  }

  String get amountDueLabel => formatRupees(amountDue);

  String get paidAmountLabel {
    final v = paidAmount ?? amountDue;
    return formatRupees(v);
  }

  /// Final bill total (rent + electricity + maintenance + other dues).
  double get billTotal => total ?? amountDue;

  /// Monthly rent component. Falls back to [amountDue] for records coming
  /// from an older server that does not send a bill breakdown yet.
  double get rentAmount => rent ?? amountDue;

  double get electricityAmount => electricity ?? 0;
  double get maintenanceAmount => maintenance ?? 0;
  double get otherDuesAmount => otherDues ?? 0;

  /// True when the API sent component-wise bill amounts.
  bool get hasBillBreakdown =>
      rent != null ||
      electricity != null ||
      maintenance != null ||
      otherDues != null ||
      electricityReading != null;

  String get billTotalLabel => formatRupees(billTotal);
}

String formatRupees(num value) {
  final s = value.toStringAsFixed(2);
  final parts = s.split('.');
  final integer = parts[0];
  final lastThree = integer.length > 3 ? integer.substring(integer.length - 3) : integer;
  final beforeLastThree = integer.length > 3 ? integer.substring(0, integer.length - 3) : '';
  String withCommas = '';
  if (beforeLastThree.isNotEmpty) {
    final chunks = beforeLastThree.split('').reversed.join();
    final grouped = _groupDigits(chunks);
    withCommas = '$grouped,$lastThree';
  } else {
    withCommas = lastThree;
  }
  return '\u20B9$withCommas';
}

String _groupDigits(String chunks) {
  final buffer = StringBuffer();
  for (var i = 0; i < chunks.length; i++) {
    if (i > 0 && i % 2 == 0) {
      buffer.write(',');
    }
    buffer.write(chunks[i]);
  }
  return buffer.toString().split('').reversed.join();
}

String formatDateLabel(DateTime date) {
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}