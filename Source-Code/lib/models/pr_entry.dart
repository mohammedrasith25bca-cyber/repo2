import '../utils/constants.dart';

/// Represents a logged personal record entry for an exercise.
///
/// Storage conventions:
/// - Weight PRs are always stored in **kilograms** (`'kg'`).
/// - Time/duration PRs are always stored in **seconds** (`'sec'`).
class PrEntry {
  const PrEntry({
    required this.id,
    required this.exerciseId,
    required this.value,
    required this.unit,
    required this.dateAchieved,
    this.notes,
  }) : assert(
          unit != 'lb' && unit != 'lbs',
          'Store weight in kg (use PrEntry.normalized for automatic conversion).',
        ),
       assert(
          unit != 'min' && unit != 'm_time' && unit != 'hr' && unit != 'h',
          'Store time in seconds (use PrEntry.normalized for automatic conversion).',
        );

  /// Creates a [PrEntry] while automatically normalizing weight to `'kg'`
  /// and time values to `'sec'` (seconds).
  factory PrEntry.normalized({
    required String id,
    required String exerciseId,
    required double value,
    required String unit,
    required DateTime dateAchieved,
    String? notes,
  }) {
    final (normalizedValue, normalizedUnit) = _normalizeUnit(value, unit);
    final trimmedNotes = notes?.trim();

    return PrEntry(
      id: id,
      exerciseId: exerciseId,
      value: normalizedValue,
      unit: normalizedUnit,
      dateAchieved: dateAchieved,
      notes: (trimmedNotes == null || trimmedNotes.isEmpty) ? null : trimmedNotes,
    );
  }

  /// Unique identifier for this PR entry.
  final String id;

  /// Foreign key referencing `Exercise.id`.
  final String exerciseId;

  /// Recorded value in canonical storage units (`kg` for weight, `sec` for time).
  final double value;

  /// Unit string (e.g., `'kg'`, `'reps'`, `'sec'`, `'km'`, `'mi'`, `'m'`).
  final String unit;

  /// Date the personal record was achieved.
  final DateTime dateAchieved;

  /// Optional notes about the attempt (e.g., "Beltless, paused rep").
  final String? notes;

  /// Returns this entry's weight in the requested [targetUnit] (`'kg'` or `'lb'`).
  ///
  /// For non-weight units, returns [value] unchanged.
  double weightIn(String targetUnit) {
    final target = targetUnit.trim().toLowerCase();
    if (unit != 'kg') return value;
    if (target == 'lb' || target == 'lbs') {
      return value * AppConstants.kgToLbFactor;
    }
    return value;
  }

  /// Returns this entry's time as a [Duration] when stored in seconds.
  Duration get asDuration => Duration(
        milliseconds: (value * 1000).round(),
      );

  PrEntry copyWith({
    String? id,
    String? exerciseId,
    double? value,
    String? unit,
    DateTime? dateAchieved,
    String? notes,
    bool clearNotes = false,
  }) {
    final nextValue = value ?? this.value;
    final nextUnit = unit ?? this.unit;
    return PrEntry.normalized(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      value: nextValue,
      unit: nextUnit,
      dateAchieved: dateAchieved ?? this.dateAchieved,
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }

  /// Serializes this entry into a SQLite / JSON compatible map.
  Map<String, dynamic> toMap() => {
        'id': id,
        'exerciseId': exerciseId,
        'value': value,
        'unit': unit,
        'dateAchieved': dateAchieved.toIso8601String(),
        'notes': notes,
      };

  /// Reconstructs a [PrEntry] from a SQLite / JSON map.
  ///
  /// Automatically normalizes any incoming weight (`lb`/`lbs`) to `kg`
  /// and time (`s`/`min`/`hr`/`h`) to `sec`.
  factory PrEntry.fromMap(Map<String, dynamic> map) {
    return PrEntry.normalized(
      id: map['id'] as String,
      exerciseId: map['exerciseId'] as String,
      value: (map['value'] as num).toDouble(),
      unit: map['unit'] as String,
      dateAchieved: DateTime.parse(
        (map['dateAchieved'] ?? map['date']) as String,
      ),
      notes: map['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory PrEntry.fromJson(Map<String, dynamic> json) => PrEntry.fromMap(json);

  static (double, String) _normalizeUnit(double value, String rawUnit) {
    final normalized = rawUnit.trim().toLowerCase();
    return switch (normalized) {
      'lb' || 'lbs' => (value / AppConstants.kgToLbFactor, 'kg'),
      'kg' || 'kgs' => (value, 'kg'),
      's' || 'sec' || 'secs' || 'second' || 'seconds' => (value, 'sec'),
      'min' || 'mins' || 'minute' || 'minutes' => (value * 60.0, 'sec'),
      'h' || 'hr' || 'hrs' || 'hour' || 'hours' => (value * 3600.0, 'sec'),
      _ => (value, normalized),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PrEntry && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'PrEntry(id: $id, exerciseId: $exerciseId, value: $value $unit, dateAchieved: ${dateAchieved.toIso8601String()}, notes: $notes)';
}
