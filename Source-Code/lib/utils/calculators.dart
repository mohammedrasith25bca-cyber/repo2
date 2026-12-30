import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../models/pr_entry.dart';
import 'formatters.dart';

/// Performance calculation helpers (estimated 1RM, scoring, and best-PR logic).
class AppCalculators {
  AppCalculators._();

  /// Estimates one-rep max using the Epley formula: `weight * (1 + reps / 30)`.
  /// For 1 rep (or null/0 reps), returns [weight] directly.
  static double estimatedOneRepMax(double weight, int? reps) {
    if (reps == null || reps <= 1) return weight;
    return weight * (1 + reps / 30.0);
  }

  /// Normalizes a [PersonalRecord] into a comparable numeric score in the
  /// target [preferredWeightUnit] (or meters for distance).
  static double normalizedScore(
    PersonalRecord record,
    Exercise exercise, {
    required String preferredWeightUnit,
  }) {
    return _normalizeValue(
      value: record.value,
      unit: record.unit,
      recordType: exercise.recordType,
      preferredWeightUnit: preferredWeightUnit,
    );
  }

  /// Compares two [PersonalRecord]s for the same [exercise].
  ///
  /// Rules:
  /// - `RecordType.fastestTime`: **lowest** value wins.
  /// - Everything else (`weight`, `reps`, `distance`, `longestDuration`):
  ///   **highest** value wins.
  /// - Tie-breaker: **earliest** calendar date wins.
  ///
  /// Returns positive if [a] is better than [b], negative if [b] is better,
  /// or `0` if both value and date are equal.
  static int compareRecords(
    PersonalRecord a,
    PersonalRecord b,
    Exercise exercise, {
    String preferredWeightUnit = 'kg',
  }) {
    final scoreA = normalizedScore(
      a,
      exercise,
      preferredWeightUnit: preferredWeightUnit,
    );
    final scoreB = normalizedScore(
      b,
      exercise,
      preferredWeightUnit: preferredWeightUnit,
    );

    return _compareScoresAndDates(
      scoreA: scoreA,
      dateA: a.date,
      scoreB: scoreB,
      dateB: b.date,
      lowerIsBetter: exercise.lowerIsBetter,
    );
  }

  /// Returns the winning [PersonalRecord] from [records] for [exercise],
  /// or `null` if [records] is empty.
  static PersonalRecord? findBestRecord(
    Iterable<PersonalRecord> records,
    Exercise exercise, {
    String preferredWeightUnit = 'kg',
  }) {
    PersonalRecord? best;
    for (final record in records) {
      if (best == null ||
          compareRecords(
                record,
                best,
                exercise,
                preferredWeightUnit: preferredWeightUnit,
              ) >
              0) {
        best = record;
      }
    }
    return best;
  }

  /// Compares two canonical [PrEntry] items for the same [exercise].
  ///
  /// Rules:
  /// - `RecordType.fastestTime`: **lowest** value wins.
  /// - Everything else: **highest** value wins.
  /// - Tie-breaker: **earliest** calendar date wins.
  static int comparePrEntries(PrEntry a, PrEntry b, Exercise exercise) {
    final scoreA = _normalizeValue(
      value: a.value,
      unit: a.unit,
      recordType: exercise.recordType,
      preferredWeightUnit: 'kg',
    );
    final scoreB = _normalizeValue(
      value: b.value,
      unit: b.unit,
      recordType: exercise.recordType,
      preferredWeightUnit: 'kg',
    );

    return _compareScoresAndDates(
      scoreA: scoreA,
      dateA: a.dateAchieved,
      scoreB: scoreB,
      dateB: b.dateAchieved,
      lowerIsBetter: exercise.lowerIsBetter,
    );
  }

  /// Returns the winning [PrEntry] from [entries] for [exercise],
  /// or `null` if [entries] is empty.
  static PrEntry? findBestPrEntry(
    Iterable<PrEntry> entries,
    Exercise exercise,
  ) {
    PrEntry? best;
    for (final entry in entries) {
      if (best == null || comparePrEntries(entry, best, exercise) > 0) {
        best = entry;
      }
    }
    return best;
  }

  /// Computes a human-readable improvement label between [latest] and [previous].
  /// Returns `null` if there is no previous record or no measurable change.
  static String? formatDelta(
    PersonalRecord latest,
    PersonalRecord previous,
    Exercise exercise, {
    required String preferredWeightUnit,
  }) {
    switch (exercise.metricType) {
      case MetricType.weight:
        final latestVal = AppFormatters.convertWeight(
          latest.value,
          latest.unit,
          preferredWeightUnit,
        );
        final prevVal = AppFormatters.convertWeight(
          previous.value,
          previous.unit,
          preferredWeightUnit,
        );
        final diff = latestVal - prevVal;
        if (diff.abs() < 0.05) {
          final repDiff = (latest.reps ?? 1) - (previous.reps ?? 1);
          if (repDiff == 0) return null;
          final sign = repDiff > 0 ? '+' : '';
          return '$sign$repDiff ${repDiff.abs() == 1 ? 'rep' : 'reps'}';
        }
        final sign = diff > 0 ? '+' : '';
        return '$sign${AppFormatters.formatNumber(diff)} $preferredWeightUnit';
      case MetricType.reps:
        final diff = latest.value.round() - previous.value.round();
        if (diff == 0) return null;
        final sign = diff > 0 ? '+' : '';
        return '$sign$diff ${diff.abs() == 1 ? 'rep' : 'reps'}';
      case MetricType.time:
        final latestSeconds = AppFormatters.convertTimeToSeconds(
          latest.value,
          latest.unit,
        );
        final previousSeconds = AppFormatters.convertTimeToSeconds(
          previous.value,
          previous.unit,
        );
        final diff = latestSeconds.round() - previousSeconds.round();
        if (diff == 0) return null;
        final sign = diff > 0 ? '+' : '-';
        return '$sign${AppFormatters.formatDuration(diff.abs().toDouble())}';
      case MetricType.distance:
        final latestM = _distanceToMeters(latest.value, latest.unit);
        final prevM = _distanceToMeters(previous.value, previous.unit);
        final diffM = latestM - prevM;
        if (diffM.abs() < 1) return null;
        final displayUnit = latest.unit;
        final diffInUnit = _metersToUnit(diffM.abs(), displayUnit);
        final sign = diffM > 0 ? '+' : '-';
        return '$sign${AppFormatters.formatNumber(diffInUnit, decimals: 2)} $displayUnit';
    }
  }

  static int _compareScoresAndDates({
    required double scoreA,
    required DateTime dateA,
    required double scoreB,
    required DateTime dateB,
    required bool lowerIsBetter,
  }) {
    final diff = lowerIsBetter ? (scoreB - scoreA) : (scoreA - scoreB);
    if (diff.abs() > 0.0001) {
      return diff > 0 ? 1 : -1;
    }

    // Earliest calendar date wins ties.
    final dayA = DateTime(dateA.year, dateA.month, dateA.day);
    final dayB = DateTime(dateB.year, dateB.month, dateB.day);
    return dayB.compareTo(dayA);
  }

  static double _normalizeValue({
    required double value,
    required String unit,
    required RecordType recordType,
    required String preferredWeightUnit,
  }) {
    return switch (recordType.metricType) {
      MetricType.weight => AppFormatters.convertWeight(
        value,
        unit,
        preferredWeightUnit,
      ),
      MetricType.reps => value,
      MetricType.time => AppFormatters.convertTimeToSeconds(value, unit),
      MetricType.distance => _distanceToMeters(value, unit),
    };
  }

  static double _distanceToMeters(double value, String unit) {
    return switch (unit) {
      'km' => value * 1000.0,
      'mi' => value * 1609.344,
      _ => value,
    };
  }

  static double _metersToUnit(double meters, String unit) {
    return switch (unit) {
      'km' => meters / 1000.0,
      'mi' => meters / 1609.344,
      _ => meters,
    };
  }
}
