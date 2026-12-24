import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

enum NotificationCategory { rent, payment, announcement, issue, moveOut }

extension NotificationCategoryLabel on NotificationCategory {
  String get label {
    switch (this) {
      case NotificationCategory.rent:
        return 'Rent';
      case NotificationCategory.payment:
        return 'Payment';
      case NotificationCategory.announcement:
        return 'Announcement';
      case NotificationCategory.issue:
        return 'Issue';
      case NotificationCategory.moveOut:
        return 'Move-Out';
    }
  }

  IconData get icon {
    switch (this) {
      case NotificationCategory.rent:
        return Icons.home_work_rounded;
      case NotificationCategory.payment:
        return Icons.receipt_long_rounded;
      case NotificationCategory.announcement:
        return Icons.campaign_rounded;
      case NotificationCategory.issue:
        return Icons.report_problem_outlined;
      case NotificationCategory.moveOut:
        return Icons.logout_rounded;
    }
  }

  Color get color {
    switch (this) {
      case NotificationCategory.rent:
        return AppColors.primary;
      case NotificationCategory.payment:
        return AppColors.success;
      case NotificationCategory.announcement:
        return AppColors.accent;
      case NotificationCategory.issue:
        return AppColors.warning;
      case NotificationCategory.moveOut:
        return AppColors.secondary;
    }
  }
}

class NotificationItem {
  final String id;
  final NotificationCategory category;
  final String title;
  final String body;
  final DateTime timestamp;
  bool read;

  NotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.timestamp,
    this.read = false,
  });
}

/// In-memory cache of the tenant's notifications.
///
/// The data itself now comes from `tenant-notifications.php` through
/// `NotificationService`; this store only keeps the latest fetched list
/// so badges (dashboard bell) and the notifications screen stay in sync.
class NotificationStore {
  NotificationStore._();
  static final NotificationStore instance = NotificationStore._();

  final List<NotificationItem> _notifications = [];
  int _unreadCount = 0;

  List<NotificationItem> get notifications =>
      List.unmodifiable(_notifications);

  int get unreadCount => _unreadCount;

  void setUnreadCount(int count) {
    _unreadCount = count < 0 ? 0 : count;
  }

  void replaceAll(List<NotificationItem> items, {int? unreadCount}) {
    _notifications
      ..clear()
      ..addAll(items);
    _unreadCount = unreadCount ??
        _notifications.where((n) => !n.read).length;
  }

  void markReadLocal(String id) {
    final item = _notifications.where((n) => n.id == id).firstOrNull;
    if (item != null && !item.read) {
      item.read = true;
      if (_unreadCount > 0) _unreadCount--;
    }
  }

  void markAllReadLocal() {
    for (final item in _notifications) {
      item.read = true;
    }
    _unreadCount = 0;
  }

  void clear() {
    _notifications.clear();
    _unreadCount = 0;
  }
}