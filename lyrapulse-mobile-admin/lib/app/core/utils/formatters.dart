import 'package:intl/intl.dart';

String fmtTime(dynamic v) {
  if (v == null || '$v'.isEmpty) return '--';
  final s = '$v';
  final d = DateTime.tryParse(s);
  if (d != null) return DateFormat('hh:mm a').format(d.toLocal());
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(s);
  if (m != null) {
    final dt = DateTime(2000, 1, 1, int.parse(m[1]!), int.parse(m[2]!));
    return DateFormat('hh:mm a').format(dt);
  }
  return s;
}

String fmtValue(dynamic v) {
  if (v == null || '$v'.isEmpty) return '-';
  if (v is bool) return v ? 'Yes' : 'No';
  if (v is String && v.length >= 16 && v.contains('T')) {
    final d = DateTime.tryParse(v);
    if (d != null) return DateFormat('dd MMM yyyy, hh:mm a').format(d.toLocal());
  }
  return '$v';
}

String labelOf(String key) {
  final s = key.replaceAll('_', ' ').trim();
  return s.isEmpty ? key : s[0].toUpperCase() + s.substring(1);
}

/// Map-la irundhu (label, value) rows - nested Map-na name edukkum, List-a skip pannum.
List<MapEntry<String, String>> detailRows(Map<String, dynamic> m) {
  const hidden = {'id', 'password', 'pin'};
  final out = <MapEntry<String, String>>[];
  m.forEach((k, v) {
    if (hidden.contains(k) || v is List) return;
    if (v is Map) {
      final mm = Map<String, dynamic>.from(v);
      final t = mm['name'] ?? mm['title'] ?? mm['label'];
      if (t != null) out.add(MapEntry(labelOf(k), '$t'));
      return;
    }
    out.add(MapEntry(labelOf(k), fmtValue(v)));
  });
  return out;
}
