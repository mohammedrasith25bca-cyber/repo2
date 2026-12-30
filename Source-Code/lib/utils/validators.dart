import 'formatters.dart';

/// Shared form and domain validation helpers for PR Book.
class AppValidators {
  AppValidators._();

  static final RegExp _strictDecimal = RegExp(r'^-?\d+(\.\d+)?$');
  static final RegExp _strictInteger = RegExp(r'^-?\d+$');

  /// Validates an exercise name: non-empty and unique (case-insensitive, trimmed).
  static String? validateExerciseName(
    String? raw, {
    required Iterable<String> existingNames,
    String? currentName,
  }) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Enter an exercise name.';
    }
    final normalized = trimmed.toLowerCase();
    final currentNormalized = currentName?.trim().toLowerCase();
    final isDuplicate = existingNames.any((name) {
      final existing = name.trim().toLowerCase();
      if (currentNormalized != null && existing == currentNormalized) {
        return false;
      }
      return existing == normalized;
    });
    if (isDuplicate) {
      return 'An exercise with this name already exists.';
    }
    return null;
  }

  /// Validates a positive, finite decimal weight value.
  static String? validateWeight(String? raw) {
    return _validatePositiveDecimal(
      raw,
      fieldLabel: 'weight',
      example: '100',
    );
  }

  /// Validates a positive, finite decimal distance value in kilometers.
  static String? validateDistanceKm(String? raw) {
    return _validatePositiveDecimal(
      raw,
      fieldLabel: 'distance',
      example: '10.5',
    );
  }

  /// Validates a positive whole-number rep count.
  static String? validateReps(String? raw, {bool optional = false}) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return optional ? null : 'Enter the number of reps.';
    }
    if (trimmed.startsWith('-')) {
      return 'Reps cannot be negative.';
    }
    if (!_strictInteger.hasMatch(trimmed)) {
      return 'Enter a whole number of reps (e.g., 12).';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return 'Enter a valid whole number of reps.';
    }
    if (parsed == 0) {
      return 'Reps must be greater than zero.';
    }
    if (parsed < 0) {
      return 'Reps cannot be negative.';
    }
    return null;
  }

  /// Validates a strict `h:mm:ss` duration greater than zero.
  static String? validateTimeHms(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Enter a time in h:mm:ss format.';
    }
    if (trimmed.startsWith('-')) {
      return 'Time cannot be negative.';
    }
    final match = RegExp(r'^(\d+):([0-5]\d):([0-5]\d)$').firstMatch(trimmed);
    if (match == null) {
      return 'Use h:mm:ss format (e.g., 0:24:12 or 1:05:30).';
    }
    final seconds = AppFormatters.parseHmsToSeconds(trimmed);
    if (seconds == null || seconds <= 0) {
      return 'Time must be greater than zero.';
    }
    return null;
  }

  /// Rejects calendar dates strictly after today.
  static String? validateDateNotFuture(DateTime date, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final candidate = DateTime(date.year, date.month, date.day);
    if (candidate.isAfter(today)) {
      return 'Date cannot be in the future.';
    }
    return null;
  }

  static String? _validatePositiveDecimal(
    String? raw, {
    required String fieldLabel,
    required String example,
  }) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Enter a $fieldLabel value.';
    }
    if (!_strictDecimal.hasMatch(trimmed)) {
      return 'Enter a valid number (e.g., $example).';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || !parsed.isFinite) {
      return 'Enter a valid finite number.';
    }
    if (parsed < 0) {
      return 'Value cannot be negative.';
    }
    if (parsed == 0) {
      return 'Value must be greater than zero.';
    }
    return null;
  }
}
