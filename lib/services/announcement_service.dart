import '../config/api_config.dart';
import '../models/support_model.dart';
import '../utils/api_json.dart';
import 'api_client.dart';

/// Reads the tenant's announcements from `tenant-announcements.php` (GET).
class AnnouncementService {
  AnnouncementService._();

  static final AnnouncementService instance = AnnouncementService._();

  Future<List<Announcement>> fetchAnnouncements() async {
    final json = await ApiClient.instance.get(ApiConfig.announcements);
    final items = json['data'] is Map<String, dynamic>
        ? extractList(json['data'] as Map<String, dynamic>)
        : extractList(json);
    return items.map(_fromApi).toList();
  }

  Announcement _fromApi(Map<String, dynamic> map) {
    final priority =
        pickString(map, ['priority', 'importance'], fallback: 'medium')
            .toLowerCase();

    return Announcement(
      id: pickString(map, ['id', 'announcement_id'], fallback: 'SA-${map.hashCode}'),
      title: pickString(map, ['title', 'subject', 'heading'], fallback: 'Announcement'),
      message: pickString(map, ['message', 'description', 'content', 'body']),
      // The panel creates announcements from the owner/admin side, so they
      // all show as OWNER (there is no system/owner flag in the API).
      source: AnnouncementSource.owner,
      priority: switch (priority) {
        'urgent' || 'high' => AnnouncementPriority.urgent,
        'important' || 'medium' => AnnouncementPriority.important,
        _ => AnnouncementPriority.normal,
      },
      imagePath: null,
      publishedAt:
          pickDateTime(map, ['created_at', 'published_at', 'posted_at', 'date']) ??
              DateTime.now(),
      author: pickString(
        map,
        ['created_by_name', 'author', 'created_by', 'posted_by'],
        fallback: 'Property Owner',
      ),
      isRead: pickBool(map, ['is_read', 'read']),
      isDraft: false,
    );
  }
}
