/// Calendar-day keys like '2026-11-29', in the device's own time zone, so a
/// day runs from local midnight to midnight (IST in India), not UTC. Every
/// streak, "practised today", daily log and chart uses these.
String dayKeyOf(DateTime d) {
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year.toString().padLeft(4, '0')}-${two(l.month)}-${two(l.day)}';
}

/// Today's local day key.
String todayKey() => dayKeyOf(DateTime.now());

/// The local day of a stored timestamp (saved as a UTC ISO string), or null.
String? dayKeyOfIso(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? null : dayKeyOf(d);
}
