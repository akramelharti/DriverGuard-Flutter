// Port of `src/utils/formatTime.ts`, plus a few locale-aware date helpers.

import 'package:intl/intl.dart';

/// `HH:MM:SS` (hours are not capped at 24).
String formatDuration(int ms) {
  final totalSeconds = (ms < 0 ? 0 : ms) ~/ 1000;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  return [hours, minutes, seconds]
      .map((v) => v.toString().padLeft(2, '0'))
      .join(':');
}

/// Local-time `YYYY-MM-DD HH:MM:SS`.
String formatTimestamp(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${pad(d.month)}-${pad(d.day)} '
      '${pad(d.hour)}:${pad(d.minute)}:${pad(d.second)}';
}

/// `0.153` -> `15.3%`.
String formatPercentage(double v, [int digits = 1]) =>
    '${(v * 100).toStringAsFixed(digits)}%';

/// Formats [d] with an intl [pattern] in [locale] ("en" / "fr"). Falls back to
/// US English when that locale's date symbols are not loaded (the app loads
/// them through the Material localizations; plain unit tests don't).
String formatDatePattern(DateTime d, String pattern, String locale) {
  try {
    return DateFormat(pattern, locale).format(d);
  } catch (_) {
    return DateFormat(pattern, 'en_US').format(d);
  }
}

/// "Saturday 21 November" / "Samedi 21 novembre".
String formatLongDate(DateTime d, String locale) {
  final text = formatDatePattern(d, 'EEEE d MMMM', locale);
  return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// "2 May · 09:00" / "2 mai · 09:00".
String formatShortDateTime(int ms, String locale) => formatDatePattern(
      DateTime.fromMillisecondsSinceEpoch(ms),
      'd MMM · HH:mm',
      locale,
    );
