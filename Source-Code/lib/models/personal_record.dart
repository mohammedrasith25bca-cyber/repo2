/// Represents a single logged personal record entry for an exercise.
class PersonalRecord {
  const PersonalRecord({
    required this.id,
    required this.exerciseId,
    required this.value,
    required this.unit,
    required this.date,
    required this.createdAt,
    this.reps,
    this.notes,
  });

  final String id;
  final String exerciseId;

  /// Primary recorded value (weight in [unit], reps count, seconds, or distance in [unit]).
  final double value;

  /// Optional rep count when logging a weight PR (e.g., 100 kg × 5 reps).
  final int? reps;

  /// Unit string such as `'kg'`, `'lb'`, `'reps'`, `'sec'`, `'km'`, `'mi'`, `'m'`.
  final String unit;

  /// Date the PR was achieved.
  final DateTime date;

  /// When this record was saved locally.
  final DateTime createdAt;

  /// Optional free-form notes (e.g., "Paused bench, beltless").
  final String? notes;

  PersonalRecord copyWith({
    String? id,
    String? exerciseId,
    double? value,
    int? reps,
    bool clearReps = false,
    String? unit,
    DateTime? date,
    DateTime? createdAt,
    String? notes,
    bool clearNotes = false,
  }) {
    return PersonalRecord(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      value: value ?? this.value,
      reps: clearReps ? null : (reps ?? this.reps),
      unit: unit ?? this.unit,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'exerciseId': exerciseId,
        'value': value,
        'reps': reps,
        'unit': unit,
        'date': date.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'notes': notes,
      };

  factory PersonalRecord.fromJson(Map<String, dynamic> json) => PersonalRecord(
        id: json['id'] as String,
        exerciseId: json['exerciseId'] as String,
        value: (json['value'] as num).toDouble(),
        reps: (json['reps'] as num?)?.toInt(),
        unit: json['unit'] as String,
        date: DateTime.parse(json['date'] as String),
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.parse(json['date'] as String),
        notes: json['notes'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PersonalRecord &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
