import '../models/exercise.dart';
import '../models/personal_record.dart';

/// Shared application constants, storage keys, and seeded starter data.
class AppConstants {
  AppConstants._();

  static const String appName = 'PR Book';
  static const String appTagline = 'Track every lift, rep, and milestone.';

  // SharedPreferences keys
  static const String keyExercises = 'pr_book_exercises_v1';
  static const String keyRecords = 'pr_book_records_v1';
  static const String keyThemeMode = 'pr_book_theme_mode_v1';
  static const String keyWeightUnit = 'pr_book_weight_unit_v1';
  static const String keyHasInitialized = 'pr_book_initialized_v1';

  // Conversion factor
  static const double kgToLbFactor = 2.2046226218;

  // Supported units
  static const List<String> weightUnits = ['kg', 'lb'];
  static const List<String> distanceUnits = ['km', 'mi', 'm'];

  /// Default exercises pre-populated on first launch.
  static List<Exercise> get defaultExercises => const [
        Exercise(
          id: 'ex_bench_press',
          name: 'Barbell Bench Press',
          category: ExerciseCategory.chest,
          recordType: RecordType.weight,
        ),
        Exercise(
          id: 'ex_incline_db_press',
          name: 'Incline Dumbbell Press',
          category: ExerciseCategory.chest,
          recordType: RecordType.weight,
        ),
        Exercise(
          id: 'ex_back_squat',
          name: 'Barbell Back Squat',
          category: ExerciseCategory.legs,
          recordType: RecordType.weight,
        ),
        Exercise(
          id: 'ex_deadlift',
          name: 'Conventional Deadlift',
          category: ExerciseCategory.back,
          recordType: RecordType.weight,
        ),
        Exercise(
          id: 'ex_barbell_row',
          name: 'Barbell Row',
          category: ExerciseCategory.back,
          recordType: RecordType.weight,
        ),
        Exercise(
          id: 'ex_pull_up',
          name: 'Pull-Ups',
          category: ExerciseCategory.back,
          recordType: RecordType.reps,
          defaultUnit: 'reps',
        ),
        Exercise(
          id: 'ex_ohp',
          name: 'Overhead Press',
          category: ExerciseCategory.shoulders,
          recordType: RecordType.weight,
        ),
        Exercise(
          id: 'ex_bicep_curl',
          name: 'Barbell Curl',
          category: ExerciseCategory.arms,
          recordType: RecordType.weight,
        ),
        Exercise(
          id: 'ex_plank',
          name: 'Plank Hold',
          category: ExerciseCategory.core,
          recordType: RecordType.longestDuration,
          defaultUnit: 'sec',
        ),
        Exercise(
          id: 'ex_5k_run',
          name: '5K Run',
          category: ExerciseCategory.cardio,
          recordType: RecordType.fastestTime,
          defaultUnit: 'sec',
        ),
        Exercise(
          id: 'ex_long_run',
          name: 'Longest Run',
          category: ExerciseCategory.cardio,
          recordType: RecordType.distance,
          defaultUnit: 'km',
        ),
      ];

  /// Realistic starter personal records loaded once on first run so the
  /// dashboard and progression chart are immediately meaningful.
  static List<PersonalRecord> buildSampleRecords({DateTime? now}) {
    final today = now ?? DateTime.now();
    DateTime daysAgo(int days) =>
        DateTime(today.year, today.month, today.day).subtract(Duration(days: days));

    return [
      PersonalRecord(
        id: 'sample_bench_1',
        exerciseId: 'ex_bench_press',
        value: 80,
        reps: 5,
        unit: 'kg',
        date: daysAgo(62),
        createdAt: daysAgo(62),
        notes: 'Solid baseline set.',
      ),
      PersonalRecord(
        id: 'sample_bench_2',
        exerciseId: 'ex_bench_press',
        value: 87.5,
        reps: 3,
        unit: 'kg',
        date: daysAgo(34),
        createdAt: daysAgo(34),
        notes: 'Clean pause on final rep.',
      ),
      PersonalRecord(
        id: 'sample_bench_3',
        exerciseId: 'ex_bench_press',
        value: 95,
        reps: 1,
        unit: 'kg',
        date: daysAgo(5),
        createdAt: daysAgo(5),
        notes: 'New 1RM milestone!',
      ),
      PersonalRecord(
        id: 'sample_squat_1',
        exerciseId: 'ex_back_squat',
        value: 110,
        reps: 5,
        unit: 'kg',
        date: daysAgo(55),
        createdAt: daysAgo(55),
      ),
      PersonalRecord(
        id: 'sample_squat_2',
        exerciseId: 'ex_back_squat',
        value: 125,
        reps: 3,
        unit: 'kg',
        date: daysAgo(12),
        createdAt: daysAgo(12),
        notes: 'Deep reps with steady tempo.',
      ),
      PersonalRecord(
        id: 'sample_deadlift_1',
        exerciseId: 'ex_deadlift',
        value: 140,
        reps: 3,
        unit: 'kg',
        date: daysAgo(45),
        createdAt: daysAgo(45),
      ),
      PersonalRecord(
        id: 'sample_deadlift_2',
        exerciseId: 'ex_deadlift',
        value: 160,
        reps: 1,
        unit: 'kg',
        date: daysAgo(8),
        createdAt: daysAgo(8),
        notes: 'Hook grip felt locked in.',
      ),
      PersonalRecord(
        id: 'sample_pullup_1',
        exerciseId: 'ex_pull_up',
        value: 12,
        unit: 'reps',
        date: daysAgo(30),
        createdAt: daysAgo(30),
      ),
      PersonalRecord(
        id: 'sample_pullup_2',
        exerciseId: 'ex_pull_up',
        value: 15,
        unit: 'reps',
        date: daysAgo(3),
        createdAt: daysAgo(3),
        notes: 'Strict dead-hang reps.',
      ),
      PersonalRecord(
        id: 'sample_5k_1',
        exerciseId: 'ex_5k_run',
        value: 1545, // 25:45
        unit: 'sec',
        date: daysAgo(40),
        createdAt: daysAgo(40),
      ),
      PersonalRecord(
        id: 'sample_5k_2',
        exerciseId: 'ex_5k_run',
        value: 1452, // 24:12
        unit: 'sec',
        date: daysAgo(14),
        createdAt: daysAgo(14),
        notes: 'Negative split on final kilometer.',
      ),
      PersonalRecord(
        id: 'sample_plank_1',
        exerciseId: 'ex_plank',
        value: 150, // 2:30
        unit: 'sec',
        date: daysAgo(20),
        createdAt: daysAgo(20),
      ),
    ];
  }
}
