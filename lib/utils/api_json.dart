/// Small helpers for reading the PHP API's JSON payloads.
///
/// The backend does not follow a strict schema, so field lookups accept
/// several common key names and coerce values safely.
library;

/// Returns the first non-null value for [keys].
dynamic pickValue(Map<String, dynamic> map, List<String> keys) {
  for (final key in keys) {
    final value = map[key];
    if (value != null) return value;
  }
  return null;
}

/// Returns the first non-empty string for [keys].
String pickString(
  Map<String, dynamic> map,
  List<String> keys, {
  String fallback = '',
}) {
  final value = pickValue(map, keys);
  if (value == null) return fallback;
  final text = value is String ? value : value.toString();
  return text.trim().isEmpty ? fallback : text;
}

/// Parses a date from the first matching key.
DateTime? pickDateTime(Map<String, dynamic> map, List<String> keys) {
  final value = pickValue(map, keys);
  if (value == null) return null;
  if (value is DateTime) return value;
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text) ??
      DateTime.tryParse(text.replaceFirst(' ', 'T'));
}

/// Reads a boolean-ish flag from the first matching key.
bool pickBool(
  Map<String, dynamic> map,
  List<String> keys, {
  bool fallback = false,
}) {
  final value = pickValue(map, keys);
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value == 1;
  final text = value.toString().toLowerCase();
  return text == '1' || text == 'true' || text == 'yes';
}

/// Extracts a list of objects from an API response.
///
/// Handles `data: [...]`, `data: { items: [...] }` (pagination) and
/// single-object payloads.
List<Map<String, dynamic>> extractList(Map<String, dynamic> json) {
  return _asList(json['data']) ?? _asList(json) ?? const [];
}

List<Map<String, dynamic>>? _asList(dynamic value) {
  if (value is List) {
    final items = value
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    return items.isEmpty && value.isNotEmpty ? null : items;
  }
  if (value is Map) {
    final map = value.cast<String, dynamic>();
    for (final key in const [
      'data',
      'items',
      'list',
      'results',
      'announcements',
      'issues',
      'records',
    ]) {
      final nested = _asList(map[key]);
      if (nested != null) return nested;
    }
    return map.isEmpty ? null : [map];
  }
  return null;
}
