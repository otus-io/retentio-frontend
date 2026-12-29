import 'package:retentio/l10n/app_localizations.dart';

/// Time left in the largest fitting unit, such as "8 min". Minutes round up;
/// hours and days round to the nearest.
String formatCountdownLabel(AppLocalizations loc, int seconds) {
  if (seconds < Duration.secondsPerMinute) return loc.countdownSeconds(seconds);
  final minutes = (seconds / Duration.secondsPerMinute).ceil();
  if (minutes < Duration.minutesPerHour) return loc.countdownMinutes(minutes);
  final hours = (seconds / Duration.secondsPerHour).round();
  if (hours < Duration.hoursPerDay) return loc.countdownHours(hours);
  return loc.countdownDays((seconds / Duration.secondsPerDay).round());
}
