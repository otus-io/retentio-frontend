import 'package:shared_preferences/shared_preferences.dart';

/// Ids recorded today on this device. Only the latest local day is kept.
class DailyLog {
  const DailyLog(this.storageKey);

  /// Holds `[local date, id, id, …]`.
  final String storageKey;

  Future<bool> contains(String id, DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    return _idsOf(prefs, now).contains(id);
  }

  Future<void> add(String id, DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, [
      localDay(now),
      ...{..._idsOf(prefs, now), id},
    ]);
  }

  List<String> _idsOf(SharedPreferences prefs, DateTime now) {
    final stored = prefs.getStringList(storageKey) ?? const [];
    return stored.firstOrNull == localDay(now) ? stored.sublist(1) : const [];
  }

  /// Local calendar date, `2026-12-27`.
  static String localDay(DateTime now) =>
      now.toLocal().toIso8601String().substring(0, 10);
}
