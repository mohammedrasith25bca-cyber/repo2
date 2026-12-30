import 'package:material_ui/material_ui.dart';

/// Underlying measurement dimension used by formatters and charts.
enum MetricType {
  weight,
  reps,
  time,
  distance;

  String get label => switch (this) {
        MetricType.weight => 'Weight',
        MetricType.reps => 'Reps',
        MetricType.time => 'Time',
        MetricType.distance => 'Distance',
      };

  static MetricType fromName(String? value) {
    return MetricType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => MetricType.weight,
    );
  }
}

/// Defines how personal records are tracked and compared for an exercise.
enum RecordType {
  weight,
  reps,
  distance,
  fastestTime,
  longestDuration;

  String get label => switch (this) {
        RecordType.weight => 'Weight',
        RecordType.reps => 'Reps',
        RecordType.distance => 'Distance',
        RecordType.fastestTime => 'Fastest Time',
        RecordType.longestDuration => 'Longest Duration',
      };

  /// Measurement dimension for input fields, formatting, and charting.
  MetricType get metricType => switch (this) {
        RecordType.weight => MetricType.weight,
        RecordType.reps => MetricType.reps,
        RecordType.distance => MetricType.distance,
        RecordType.fastestTime => MetricType.time,
        RecordType.longestDuration => MetricType.time,
      };

  /// Whether a smaller value represents a better personal record.
  bool get lowerIsBetter => this == RecordType.fastestTime;

  static RecordType fromName(String? value) {
    return RecordType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => RecordType.weight,
    );
  }

  /// Derives a [RecordType] from legacy `metricType` + `lowerIsBetter` fields.
  static RecordType fromLegacy({
    required String? metricTypeName,
    bool lowerIsBetter = false,
  }) {
    final metric = MetricType.fromName(metricTypeName);
    return switch (metric) {
      MetricType.weight => RecordType.weight,
      MetricType.reps => RecordType.reps,
      MetricType.distance => RecordType.distance,
      MetricType.time =>
        lowerIsBetter ? RecordType.fastestTime : RecordType.longestDuration,
    };
  }
}

/// Broad workout category for organizing exercises.
enum ExerciseCategory {
  chest,
  back,
  legs,
  shoulders,
  arms,
  core,
  cardio,
  other;

  String get label => switch (this) {
        ExerciseCategory.chest => 'Chest',
        ExerciseCategory.back => 'Back',
        ExerciseCategory.legs => 'Legs',
        ExerciseCategory.shoulders => 'Shoulders',
        ExerciseCategory.arms => 'Arms',
        ExerciseCategory.core => 'Core',
        ExerciseCategory.cardio => 'Cardio',
        ExerciseCategory.other => 'Other',
      };

  IconData get icon => switch (this) {
        ExerciseCategory.chest => Icons.fitness_center_rounded,
        ExerciseCategory.back => Icons.accessibility_new_rounded,
        ExerciseCategory.legs => Icons.directions_walk_rounded,
        ExerciseCategory.shoulders => Icons.sports_gymnastics_rounded,
        ExerciseCategory.arms => Icons.front_hand_rounded,
        ExerciseCategory.core => Icons.self_improvement_rounded,
        ExerciseCategory.cardio => Icons.directions_run_rounded,
        ExerciseCategory.other => Icons.bolt_rounded,
      };

  static ExerciseCategory fromName(String? value) {
    return ExerciseCategory.values.firstWhere(
      (cat) => cat.name == value,
      orElse: () => ExerciseCategory.other,
    );
  }
}

/// Represents a trackable workout exercise.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.recordType,
    this.category = ExerciseCategory.other,
    this.isCustom = false,
    this.defaultUnit,
  });

  final String id;
  final String name;
  final RecordType recordType;
  final ExerciseCategory category;
  final bool isCustom;

  /// Optional preferred unit override (e.g., `'km'`, `'m'`, `'sec'`).
  final String? defaultUnit;

  /// Underlying measurement dimension derived from [recordType].
  MetricType get metricType => recordType.metricType;

  /// True for [RecordType.fastestTime], where lower values beat higher ones.
  bool get lowerIsBetter => recordType.lowerIsBetter;

  Exercise copyWith({
    String? id,
    String? name,
    RecordType? recordType,
    ExerciseCategory? category,
    bool? isCustom,
    String? defaultUnit,
  }) {
    return Exercise(
      id: id ?? this.id,
      name: name ?? this.name,
      recordType: recordType ?? this.recordType,
      category: category ?? this.category,
      isCustom: isCustom ?? this.isCustom,
      defaultUnit: defaultUnit ?? this.defaultUnit,
    );
  }

  /// Serializes this exercise into a SQLite / JSON compatible map.
  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'recordType': recordType.name,
        'category': category.name,
        'isCustom': isCustom ? 1 : 0,
        'defaultUnit': defaultUnit,
      };

  /// Reconstructs an [Exercise] from a SQLite / JSON map.
  ///
  /// Also supports legacy maps that stored `metricType` and `lowerIsBetter`.
  factory Exercise.fromMap(Map<String, dynamic> map) {
    final rawRecordType = map['recordType'] as String?;
    final recordType = rawRecordType != null
        ? RecordType.fromName(rawRecordType)
        : RecordType.fromLegacy(
            metricTypeName: map['metricType'] as String?,
            lowerIsBetter:
                map['lowerIsBetter'] == true || map['lowerIsBetter'] == 1,
          );

    final rawIsCustom = map['isCustom'];
    final isCustom = rawIsCustom == true || rawIsCustom == 1;

    return Exercise(
      id: map['id'] as String,
      name: map['name'] as String,
      recordType: recordType,
      category: ExerciseCategory.fromName(map['category'] as String?),
      isCustom: isCustom,
      defaultUnit: map['defaultUnit'] as String?,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory Exercise.fromJson(Map<String, dynamic> json) =>
      Exercise.fromMap(json);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Exercise && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
