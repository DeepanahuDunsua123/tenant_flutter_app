import '../config/api_config.dart';
import '../models/notification_model.dart';
import '../utils/api_json.dart';
import 'api_client.dart';

/// Maps the API notification `category` value to [NotificationCategory].
NotificationCategory notificationCategoryFromApi(String raw) {
  final value = raw.trim().toLowerCase().replaceAll('-', '_');
  switch (value) {
    case 'rent':
    case 'rent_due':
    case 'bill':
      return NotificationCategory.rent;
    case 'payment':
    case 'payments':
      return NotificationCategory.payment;
    case 'issue':
    case 'issues':
    case 'ticket':
    case 'maintenance':
      return NotificationCategory.issue;
    case 'move_out':
    case 'moveout':
      return NotificationCategory.moveOut;
    case 'announcement':
    case 'announcements':
    case 'notice':
    case 'general':
    default:
      return NotificationCategory.announcement;
  }
}

/// Builds a [NotificationItem] from `tenantNotificationPayload()` output.
NotificationItem notificationItemFromApi(Map<String, dynamic> map) {
  final category = pickString(map, ['category']);
  return NotificationItem(
    id: pickString(
      map,
      ['id', 'notification_id'],
      fallback: 'NT-${map.hashCode}',
    ),
    category: notificationCategoryFromApi(category),
    title: pickString(map, ['title'], fallback: 'Notification'),
    body: pickString(map, ['body', 'message']),
    timestamp:
        pickDateTime(map, ['timestamp', 'created_at']) ?? DateTime.now(),
    read: pickBool(map, ['read', 'is_read']),
  );
}

/// Reads and updates tenant notifications via `tenant-notifications.php`.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  /// Fetches all notifications (newest first) and refreshes [NotificationStore].
  Future<List<NotificationItem>> fetchNotifications() async {
    final json = await ApiClient.instance.get(ApiConfig.notifications);
    final data = json['data'];
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};

    final raw = map['notifications'];
    final items = <NotificationItem>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map) {
          items.add(notificationItemFromApi(entry.cast<String, dynamic>()));
        }
      }
    }
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final unread = pickInt(map, ['unread_count']) ??
        items.where((n) => !n.read).length;
    NotificationStore.instance.replaceAll(items, unreadCount: unread);
    return items;
  }

  /// Marks a single notification as read on the server + local store.
  Future<void> markRead(String id) async {
    final json = await ApiClient.instance.post(ApiConfig.notifications, {
      'action': 'mark_read',
      'id': id,
    });
    final data = json['data'];
    NotificationStore.instance.markReadLocal(id);
    if (data is Map<String, dynamic>) {
      final unread = pickInt(data, ['unread_count']);
      if (unread != null) NotificationStore.instance.setUnreadCount(unread);
    }
  }

  /// Marks every notification as read on the server + local store.
  Future<void> markAllRead() async {
    final json = await ApiClient.instance.post(ApiConfig.notifications, {
      'action': 'mark_all_read',
    });
    final data = json['data'];
    NotificationStore.instance.markAllReadLocal();
    if (data is Map<String, dynamic>) {
      final unread = pickInt(data, ['unread_count']);
      if (unread != null) NotificationStore.instance.setUnreadCount(unread);
    }
  }
}
