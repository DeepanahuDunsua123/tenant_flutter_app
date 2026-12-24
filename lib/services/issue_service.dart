import '../config/api_config.dart';
import '../models/support_model.dart';
import 'api_client.dart';

/// Reads the tenant's maintenance issues from `tenant-issues.php` (GET)
/// and reports new ones (POST).
class IssueService {
  IssueService._();

  static final IssueService instance = IssueService._();

  Future<List<Issue>> fetchIssues() async {
    final json = await ApiClient.instance.get(ApiConfig.issues);
    final data = json['data'];
    final items = data is Map<String, dynamic>
        ? _asListOfMaps(data['issues'])
        : const <Map<String, dynamic>>[];
    return items.map(_fromApi).toList();
  }

  /// Reports a new issue (multipart: text fields + up to 6 photos).
  Future<Issue> reportIssue({
    required String message,
    required IssueCategory category,
    required IssuePriority priority,
    String? subject,
    String? customCategory,
    String? location,
    List<String> photoPaths = const [],
  }) async {
    final files = <String, String>{};
    // PHP parses bracket names into $_FILES['photos'][i], which is what
    // tenant-issues.php expects (up to 6 photos).
    for (var i = 0; i < photoPaths.length && i < 6; i++) {
      files['photos[$i]'] = photoPaths[i];
    }

    final json = await ApiClient.instance.postMultipart(
      ApiConfig.issues,
      fields: {
        'message': message,
        'category': customCategory != null && customCategory.isNotEmpty
            ? customCategory
            : _categoryKey(category),
        if (customCategory != null && customCategory.isNotEmpty)
          'custom_category': customCategory,
        'priority': _priorityKey(priority),
        if (subject != null && subject.isNotEmpty) 'subject': subject,
        if (location != null && location.isNotEmpty) 'location': location,
      },
      files: files,
    );

    final data = json['data'];
    if (data is Map<String, dynamic> && data['issue'] is Map<String, dynamic>) {
      return _fromApi(data['issue'] as Map<String, dynamic>);
    }
    // Fallback: build a minimal issue from what we sent.
    final now = DateTime.now();
    return Issue(
      id: 'ISS-${now.millisecondsSinceEpoch}',
      tenantName: '',
      room: location ?? '',
      message: message,
      photos: photoPaths,
      category: category,
      location: location ?? '',
      priority: priority,
      createdAt: now,
      status: IssueStatus.pendingReview,
      timeline: [
        TimelineEvent(
          status: IssueStatus.pendingReview,
          timestamp: now,
          note: 'Issue reported by tenant',
        ),
      ],
      lastUpdated: now,
    );
  }

  /* ------------------------------------------------------------------ */
  /* Mapping: API payload -> Flutter models                             */
  /* ------------------------------------------------------------------ */

  Issue _fromApi(Map<String, dynamic> map) {
    final createdAt =
        _parseDate(map['created_at'] ?? map['reported_at'] ?? map['date']) ??
            DateTime.now();
    final lastUpdated =
        _parseDate(map['last_updated'] ?? map['updated_at']) ?? createdAt;
    final status = _statusFrom('${map['status'] ?? ''}');

    return Issue(
      id: '${map['id'] ?? map['ticket_code'] ?? map['ticket_id'] ?? ''}',
      tenantName: '${map['tenant_name'] ?? map['name'] ?? ''}',
      room: '${map['room'] ?? map['room_number'] ?? ''}',
      message: '${map['message'] ?? map['description'] ?? map['subject'] ?? ''}',
      photos: _photosFrom(map['photos']),
      category: _categoryFrom('${map['category'] ?? ''}'),
      location: '${map['location'] ?? ''}',
      priority: _priorityFrom('${map['priority'] ?? ''}'),
      createdAt: createdAt,
      status: status,
      timeline: _timelineFrom(map['timeline'], status, lastUpdated),
      lastUpdated: lastUpdated,
      rejectionReason: map['rejection_reason'] is String &&
              (map['rejection_reason'] as String).isNotEmpty
          ? map['rejection_reason'] as String
          : null,
      resolutionNote: map['resolution_note'] is String &&
              (map['resolution_note'] as String).isNotEmpty
          ? map['resolution_note'] as String
          : null,
    );
  }

  List<TimelineEvent> _timelineFrom(
    dynamic raw,
    IssueStatus fallbackStatus,
    DateTime fallbackTime,
  ) {
    if (raw is List && raw.isNotEmpty) {
      final events = <TimelineEvent>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final map = item.cast<String, dynamic>();
        events.add(
          TimelineEvent(
            status: _statusFrom('${map['status'] ?? ''}'),
            note: map['note'] is String ? map['note'] as String : null,
            timestamp: _parseDate(map['timestamp'] ?? map['changed_at']) ??
                fallbackTime,
          ),
        );
      }
      if (events.isNotEmpty) return events;
    }
    return [
      TimelineEvent(
        status: fallbackStatus,
        timestamp: fallbackTime,
        note: 'Issue reported by tenant',
      ),
    ];
  }

  DateTime? _parseDate(dynamic value) {
    if (value is DateTime) return value;
    if (value == null) return null;
    final text = value.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text) ??
        DateTime.tryParse(text.replaceFirst(' ', 'T'));
  }

  List<String> _photosFrom(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (value is String && value.isNotEmpty) return [value];
    return const [];
  }

  IssueStatus _statusFrom(String raw) {
    final status = raw.toLowerCase().replaceAll('-', '_');
    if (status.contains('progress') || status.contains('working')) {
      return IssueStatus.inProgress;
    }
    if (status.contains('review') && !status.contains('pending')) {
      return IssueStatus.underReview;
    }
    if (status.contains('resolve') ||
        status.contains('complete') ||
        status.contains('done')) {
      return IssueStatus.resolved;
    }
    if (status.contains('reject') || status.contains('decline')) {
      return IssueStatus.rejected;
    }
    if (status.contains('close')) return IssueStatus.closed;
    return IssueStatus.pendingReview;
  }

  IssueCategory _categoryFrom(String raw) {
    final text = raw.toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
    return switch (text) {
      'plumbing' => IssueCategory.plumbing,
      'electricity' => IssueCategory.electricity,
      'internet' => IssueCategory.internet,
      'cleaning' => IssueCategory.cleaning,
      'furniture' => IssueCategory.furniture,
      'appliance' => IssueCategory.appliance,
      'security' => IssueCategory.security,
      'water_supply' || 'water' => IssueCategory.waterSupply,
      'property_damage' || 'damage' => IssueCategory.propertyDamage,
      _ => IssueCategory.other,
    };
  }

  IssuePriority _priorityFrom(String raw) {
    return switch (raw.toLowerCase()) {
      'urgent' => IssuePriority.urgent,
      'high' => IssuePriority.high,
      'low' => IssuePriority.low,
      _ => IssuePriority.medium,
    };
  }

  /* ------------------------------------------------------------------ */
  /* Mapping: Flutter models -> API keys                                */
  /* ------------------------------------------------------------------ */

  static String _categoryKey(IssueCategory category) {
    return switch (category) {
      IssueCategory.plumbing => 'plumbing',
      IssueCategory.electricity => 'electricity',
      IssueCategory.internet => 'internet',
      IssueCategory.cleaning => 'cleaning',
      IssueCategory.furniture => 'furniture',
      IssueCategory.appliance => 'appliance',
      IssueCategory.security => 'security',
      IssueCategory.waterSupply => 'water_supply',
      IssueCategory.propertyDamage => 'property_damage',
      IssueCategory.other => 'other',
    };
  }

  static String _priorityKey(IssuePriority priority) {
    return switch (priority) {
      IssuePriority.low => 'low',
      IssuePriority.medium => 'medium',
      IssuePriority.high => 'high',
      IssuePriority.urgent => 'urgent',
    };
  }

  static List<Map<String, dynamic>> _asListOfMaps(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
  }
}
