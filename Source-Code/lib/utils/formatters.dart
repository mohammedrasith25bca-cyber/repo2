import 'package:intl/intl.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import 'constants.dart';

/// Formatting and unit-conversion helpers for PR values and dates.
class AppFormatters {
  AppFormatters._();

  static final DateFormat _shortDate = DateFormat('d MMM y');
  static final DateFormat _monthDay = DateFormat('d MMM');
  static final DateFormat _monthYear = DateFormat('MMMM y');
  static final DateFormat _groupDate = DateFormat('EEEE, d MMM y');

  /// Converts a weight value from [fromUnit] to [toUnit] (`'kg'` or `'lb'`).
  static double convertWeight(double value, String fromUnit, String toUnit) {
    if (fromUnit == toUnit) return value;
    if (fromUnit == 'kg' && toUnit == 'lb') {
      return value * AppConstants.kgToLbFactor;
    }
    if (fromUnit == 'lb' && toUnit == 'kg') {
      return value / AppConstants.kgToLbFactor;
    }
    return value;
  }

  /// Formats a numeric value cleanly (no trailing `.0`).
  static String formatNumber(double value, {int decimals = 1}) {
    if ((value - value.roundToDouble()).abs() < 0.05) {
      return value.round().toString();
    }
    return value.toStringAsFixed(decimals).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  /// Formats a duration in seconds as `m:ss` or `h:mm:ss`.
  static String formatDuration(double totalSeconds) {
    final rounded = totalSeconds.round();
    final hours = rounded ~/ 3600;
    final minutes = (rounded % 3600) ~/ 60;
    final seconds = rounded % 60;
    final sStr = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final mStr = minutes.toString().padLeft(2, '0');
      return '$hours:$mStr:$sStr';
    }
    return '$minutes:$sStr';
  }

  /// Always formats a duration in seconds as `h:mm:ss` (e.g., `0:24:12`).
  static String formatHms(double totalSeconds) {
    final rounded = totalSeconds.round();
    final hours = rounded ~/ 3600;
    final minutes = (rounded % 3600) ~/ 60;
    final seconds = rounded % 60;
    final mStr = minutes.toString().padLeft(2, '0');
    final sStr = seconds.toString().padLeft(2, '0');
    return '$hours:$mStr:$sStr';
  }

  /// Strictly parses an `h:mm:ss` duration string into total seconds.
  /// Returns `null` if the format is invalid or the duration is zero.
  static double? parseHmsToSeconds(String raw) {
    final trimmed = raw.trim();
    final match = RegExp(r'^(\d+):([0-5]\d):([0-5]\d)$').firstMatch(trimmed);
    if (match == null) return null;
    final hrs = int.parse(match.group(1)!);
    final mins = int.parse(match.group(2)!);
    final secs = int.parse(match.group(3)!);
    final total = hrs * 3600 + mins * 60 + secs;
    return total > 0 ? total.toDouble() : null;
  }

  /// Parses a duration string (`ss`, `m:ss`, or `h:mm:ss`) into total seconds.
  /// Returns `null` if invalid or non-positive.
  static double? parseDurationToSeconds(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (!trimmed.contains(':')) {
      final secs = double.tryParse(trimmed);
      if (secs == null || secs <= 0) return null;
      return secs;
    }

    final parts = trimmed.split(':');
    if (parts.length == 2) {
      final mins = int.tryParse(parts[0]);
      final secs = int.tryParse(parts[1]);
      if (mins == null || secs == null || mins < 0 || secs < 0 || secs >= 60) {
        return null;
      }
      final total = mins * 60 + secs;
      return total > 0 ? total.toDouble() : null;
    }

    if (parts.length == 3) {
      final hrs = int.tryParse(parts[0]);
      final mins = int.tryParse(parts[1]);
      final secs = int.tryParse(parts[2]);
      if (hrs == null ||
          mins == null ||
          secs == null ||
          hrs < 0 ||
          mins < 0 ||
          secs < 0 ||
          mins >= 60 ||
          secs >= 60) {
        return null;
      }
      final total = hrs * 3600 + mins * 60 + secs;
      return total > 0 ? total.toDouble() : null;
    }

    return null;
  }

  /// Formats a [PersonalRecord] value for display in the user's [preferredWeightUnit].
  static String formatRecordValue(
    PersonalRecord record,
    MetricType metricType, {
    required String preferredWeightUnit,
    bool includeReps = true,
  }) {
    switch (metricType) {
      case MetricType.weight:
        final converted =
            convertWeight(record.value, record.unit, preferredWeightUnit);
        final numStr = formatNumber(converted);
        if (includeReps && record.reps != null && record.reps! > 0) {
          return '$numStr $preferredWeightUnit × ${record.reps}';
        }
        return '$numStr $preferredWeightUnit';
      case MetricType.reps:
        final count = record.value.round();
        return '$count ${count == 1 ? 'rep' : 'reps'}';
      case MetricType.time:
        return formatDuration(convertTimeToSeconds(record.value, record.unit));
      case MetricType.distance:
        return '${formatNumber(record.value, decimals: 2)} ${record.unit}';
    }
  }

  /// Converts a supported time value to seconds.
  static double convertTimeToSeconds(double value, String unit) {
    final normalized = unit.trim().toLowerCase();
    return switch (normalized) {
      'min' || 'mins' || 'minute' || 'minutes' => value * 60.0,
      'h' || 'hr' || 'hrs' || 'hour' || 'hours' => value * 3600.0,
      _ => value,
    };
  }

  /// Formats a raw metric score (e.g., for chart axis labels or 1RM).
  static String formatScore(
    double value,
    MetricType metricType, {
    required String unit,
  }) {
    return switch (metricType) {
      MetricType.weight => '${formatNumber(value)} $unit',
      MetricType.reps => '${value.round()}',
      MetricType.time => formatDuration(value),
      MetricType.distance => '${formatNumber(value, decimals: 2)} $unit',
    };
  }

  static String formatDate(DateTime date) => _shortDate.format(date);

  static String formatMonthDay(DateTime date) => _monthDay.format(date);

  static String formatMonthYear(DateTime date) => _monthYear.format(date);

  static String formatGroupDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return _groupDate.format(date);
  }

  static String formatRelativeDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff > 1 && diff < 7) return '${diff}d ago';
    if (diff >= 7 && diff < 30) return '${diff ~/ 7}w ago';
    return _shortDate.format(date);
  }
}
