import '../config/api_config.dart';
import '../models/move_out_model.dart';
import '../utils/api_json.dart';
import 'api_client.dart';

/// Maps the API move-out `status` key to [MoveOutStatus].
MoveOutStatus moveOutStatusFromApi(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'approved':
      return MoveOutStatus.approved;
    case 'released':
      return MoveOutStatus.released;
    case 'rejected':
      return MoveOutStatus.rejected;
    case 'pending':
    default:
      return MoveOutStatus.pending;
  }
}

/// Maps the API `room_status` key to [RoomStatus].
RoomStatus roomStatusFromApi(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'release_approved':
      return RoomStatus.releaseApproved;
    case 'available':
      return RoomStatus.available;
    case 'occupied':
    default:
      return RoomStatus.occupied;
  }
}

/// Builds a [Settlement] from the API `settlement` object.
Settlement settlementFromApi(Map<String, dynamic> map) {
  return Settlement(
    totalDue: pickDouble(map, ['total_due']) ?? 0,
    totalPaid: pickDouble(map, ['total_paid']) ?? 0,
    outstanding: pickDouble(map, ['outstanding']) ?? 0,
    securityDeposit: pickDouble(map, ['security_deposit']) ?? 0,
    deductions: pickDouble(map, ['deductions']) ?? 0,
    refundAmount: pickDouble(map, ['refund_amount']) ?? 0,
  );
}

/// Builds a [MoveOutRequest] from `tenantMoveOutPayload()` API output.
MoveOutRequest moveOutRequestFromApi(Map<String, dynamic> map) {
  final submittedAt =
      pickDateTime(map, ['submitted_at', 'created_at']) ?? DateTime.now();
  final statusRaw = pickString(map, ['status'], fallback: 'pending');

  final timeline = <MoveOutEvent>[];
  final rawTimeline = map['timeline'];
  if (rawTimeline is List) {
    for (final entry in rawTimeline) {
      if (entry is! Map) continue;
      final event = entry.cast<String, dynamic>();
      timeline.add(
        MoveOutEvent(
          status: moveOutStatusFromApi(
            pickString(event, ['status'], fallback: 'pending'),
          ),
          note: _nullableString(event, ['note']),
          timestamp:
              pickDateTime(event, ['timestamp', 'created_at']) ?? submittedAt,
        ),
      );
    }
  }
  if (timeline.isEmpty) {
    timeline.add(
      MoveOutEvent(
        status: moveOutStatusFromApi(statusRaw),
        timestamp: submittedAt,
        note: 'Move-out request submitted by tenant',
      ),
    );
  }

  final roomLabel = pickString(map, ['room_label']);
  final roomNumber = pickString(map, ['room_number']);
  String roomText;
  if (roomLabel.isNotEmpty) {
    roomText = roomLabel;
  } else if (roomNumber.isNotEmpty) {
    roomText = 'Room $roomNumber';
  } else {
    roomText = '-';
  }

  final settlementRaw = map['settlement'];
  final securityDeposit = pickDouble(map, ['security_deposit']);
  Settlement? settlement;
  if (settlementRaw is Map) {
    settlement = settlementFromApi(settlementRaw.cast<String, dynamic>());
  } else if (securityDeposit != null) {
    settlement = Settlement(
      totalDue: 0,
      totalPaid: 0,
      outstanding: 0,
      securityDeposit: securityDeposit,
      deductions: 0,
      refundAmount: securityDeposit,
    );
  }

  final roomStatusRaw = pickString(map, ['room_status']);
  final requestId = pickString(map, ['id']);
  final reqNum = pickInt(map, ['request_id']);

  return MoveOutRequest(
    id: requestId.isNotEmpty
        ? requestId
        : (reqNum != null
              ? 'MO-${reqNum.toString().padLeft(4, '0')}'
              : 'MO-0000'),
    tenantName: pickString(map, ['tenant_name'], fallback: 'Tenant'),
    tenantPhone: pickString(map, ['tenant_phone']),
    buildingName: _nullableString(map, ['building_name']),
    roomNumber: roomText,
    propertyAddress: pickString(map, ['property_address']),
    monthlyRent: pickDouble(map, ['monthly_rent']) ?? 0,
    moveInDate:
        pickDateTime(map, ['move_in_date']) ??
        pickDateTime(map, ['requested_move_out_date']) ??
        submittedAt,
    requestedMoveOutDate:
        pickDateTime(map, ['requested_move_out_date']) ?? submittedAt,
    reason: pickString(map, ['reason']),
    noticePeriodDays: pickInt(map, ['notice_period_days']) ?? 0,
    submittedAt: submittedAt,
    status: moveOutStatusFromApi(statusRaw),
    timeline: timeline,
    roomStatus: roomStatusRaw.isEmpty
        ? null
        : roomStatusFromApi(roomStatusRaw),
    settlement: settlement,
    apiStayDurationMonths: pickInt(map, ['stay_duration_months']),
    decidedAt: pickDateTime(map, ['decided_at']),
    rejectedBy: _nullableString(map, ['rejected_by']),
    rejectionReason: _nullableString(map, ['rejection_reason']),
    releasedDate: pickDateTime(map, ['released_date']),
    resolvedBy: _nullableString(map, ['resolved_by']),
    statementGeneratedAt: pickDateTime(map, ['statement_generated_at']),
  );
}

String? _nullableString(Map<String, dynamic> map, List<String> keys) {
  final value = pickString(map, keys);
  return value.isEmpty ? null : value;
}

/// Move-out state returned by `GET tenant-moveout.php`.
class MoveOutOverview {
  final MoveOutRequest? latest;
  final MoveOutRequest? activeRequest;
  final bool canRequest;
  final String? eligibilityReason;
  final List<MoveOutRequest> requests;
  final Settlement? settlementPreview;
  final int minNoticeDays;
  final DateTime? earliestMoveOutDate;

  const MoveOutOverview({
    required this.latest,
    required this.activeRequest,
    required this.canRequest,
    required this.eligibilityReason,
    required this.requests,
    required this.settlementPreview,
    required this.minNoticeDays,
    required this.earliestMoveOutDate,
  });

  /// The request whose status should be shown by default.
  MoveOutRequest? get currentRequest => activeRequest ?? latest;
}

/// Submits and reads move-out requests via `tenant-moveout.php`.
class MoveOutService {
  MoveOutService._();

  static final MoveOutService instance = MoveOutService._();

  Future<MoveOutOverview> fetchOverview() async {
    final json = await ApiClient.instance.get(ApiConfig.moveOut);
    final data = json['data'];
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};

    MoveOutRequest? parseRequest(dynamic raw) {
      if (raw is Map<String, dynamic>) return moveOutRequestFromApi(raw);
      if (raw is Map) return moveOutRequestFromApi(raw.cast<String, dynamic>());
      return null;
    }

    final requests = <MoveOutRequest>[];
    final rawRequests = map['requests'];
    if (rawRequests is List) {
      for (final raw in rawRequests) {
        final request = parseRequest(raw);
        if (request != null) requests.add(request);
      }
    }

    final eligibility = map['eligibility'] is Map
        ? (map['eligibility'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final canRequest =
        pickBool(map, ['can_request']) ||
        pickBool(eligibility, ['can_request']);
    final reason = pickString(eligibility, ['reason']);

    Settlement? preview;
    final rawPreview = map['settlement_preview'];
    if (rawPreview is Map) {
      preview = settlementFromApi(rawPreview.cast<String, dynamic>());
    }

    return MoveOutOverview(
      latest: parseRequest(map['move_out']),
      activeRequest: parseRequest(map['active_request']),
      canRequest: canRequest,
      eligibilityReason: reason.isEmpty ? null : reason,
      requests: requests,
      settlementPreview: preview,
      minNoticeDays: pickInt(map, ['min_notice_days']) ?? 30,
      earliestMoveOutDate: pickDateTime(map, ['earliest_move_out_date']),
    );
  }

  Future<MoveOutRequest> fetchRequest(String id) async {
    final json = await ApiClient.instance.get('${ApiConfig.moveOut}?id=$id');
    final data = json['data'];
    if (data is Map<String, dynamic>) {
      final raw = data['move_out'];
      if (raw is Map<String, dynamic>) return moveOutRequestFromApi(raw);
      if (raw is Map) return moveOutRequestFromApi(raw.cast<String, dynamic>());
    }
    throw const ApiException('Could not load the move-out request.');
  }

  Future<MoveOutRequest> submitRequest({
    required DateTime requestedMoveOutDate,
    required String reason,
  }) async {
    final json = await ApiClient.instance.post(ApiConfig.moveOut, {
      'requested_move_out_date': _dateOnly(requestedMoveOutDate),
      'reason': reason,
    });
    final data = json['data'];
    if (data is Map<String, dynamic>) {
      final raw = data['move_out'];
      if (raw is Map<String, dynamic>) return moveOutRequestFromApi(raw);
      if (raw is Map) return moveOutRequestFromApi(raw.cast<String, dynamic>());
    }
    throw const ApiException(
      'Move-out request submitted, but the request details could not be loaded.',
    );
  }

  String _dateOnly(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }
}
