import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pr_book/main.dart';
import 'package:pr_book/models/exercise.dart';
import 'package:pr_book/models/personal_record.dart';
import 'package:pr_book/models/pr_entry.dart';
import 'package:pr_book/providers/pr_provider.dart';
import 'package:pr_book/providers/settings_provider.dart';
import 'package:pr_book/screens/exercise_detail_screen.dart';
import 'package:pr_book/screens/log_pr_screen.dart';
import 'package:pr_book/services/storage_service.dart';
import 'package:pr_book/utils/calculators.dart';
import 'package:pr_book/utils/formatters.dart';
import 'package:pr_book/utils/theme.dart';
import 'package:pr_book/utils/validators.dart';
import 'package:pr_book/widgets/history_tile.dart';
import 'package:provider/provider.dart';

class _InMemoryStorageService implements StorageService {
  bool _initialized = false;
  List<Exercise> _exercises = [];
  List<PersonalRecord> _records = [];
  ThemeMode _themeMode = ThemeMode.system;
  String _weightUnit = 'kg';

  @override
  Future<bool> hasInitialized() async => _initialized;

  @override
  Future<void> setInitialized(bool value) async => _initialized = value;

  @override
  Future<List<Exercise>> loadExercises() async => List.from(_exercises);

  @override
  Future<void> saveExercises(List<Exercise> exercises) async =>
      _exercises = List.from(exercises);

  @override
  Future<List<PersonalRecord>> loadRecords() async => List.from(_records);

  @override
  Future<void> saveRecords(List<PersonalRecord> records) async =>
      _records = List.from(records);

  @override
  Future<ThemeMode> loadThemeMode() async => _themeMode;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _themeMode = mode;

  @override
  Future<String> loadPreferredWeightUnit() async => _weightUnit;

  @override
  Future<void> savePreferredWeightUnit(String unit) async => _weightUnit = unit;
}

class _FailingStorageService extends _InMemoryStorageService {
  @override
  Future<bool> hasInitialized() async => throw Exception('Disk unavailable');
}

class _FailingSettingsStorageService extends _InMemoryStorageService {
  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    throw StateError('Preferences unavailable');
  }

  @override
  Future<void> savePreferredWeightUnit(String unit) async {
    throw StateError('Preferences unavailable');
  }
}

class _FailingRecordWriteStorageService extends _InMemoryStorageService {
  @override
  Future<void> saveRecords(List<PersonalRecord> records) async {
    throw StateError('Storage write failed');
  }
}

Future<PrProvider> _openAddRecordForm(
  WidgetTester tester,
  _InMemoryStorageService storage,
  String exerciseId, {
  PersonalRecord? existingRecord,
}) async {
  final prProvider = PrProvider(storage);
  await prProvider.load();
  final settingsProvider = SettingsProvider(storage);
  await settingsProvider.load();

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<PrProvider>.value(value: prProvider),
        ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LogPrScreen(
                        initialExerciseId: exerciseId,
                        existingRecord: existingRecord,
                      ),
                    ),
                  );
                },
                child: const Text('Open Add Record Form'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open Add Record Form'));
  await tester.pumpAndSettle();
  return prProvider;
}

void main() {
  group('AppFormatters & AppCalculators', () {
    test('converts weight between kg and lb in both directions', () {
      final lb = AppFormatters.convertWeight(100, 'kg', 'lb');
      expect(lb, closeTo(220.46, 0.05));
      expect(AppFormatters.convertWeight(lb, 'lb', 'kg'), closeTo(100, 0.01));
      expect(AppFormatters.convertWeight(100, 'kg', 'kg'), 100);
    });

    test('normalizes time units for display and improvement deltas', () {
      const run = Exercise(
        id: 'mixed_time_units',
        name: 'Mixed Unit Run',
        recordType: RecordType.fastestTime,
      );
      final previous = PersonalRecord(
        id: 'previous',
        exerciseId: run.id,
        value: 1500,
        unit: 'sec',
        date: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      );
      final latest = PersonalRecord(
        id: 'latest',
        exerciseId: run.id,
        value: 24,
        unit: 'min',
        date: DateTime(2026, 12, 2),
        createdAt: DateTime(2026, 12, 2),
      );

      expect(AppFormatters.convertTimeToSeconds(24, 'min'), 1440);
      expect(
        AppFormatters.formatRecordValue(
          latest,
          run.metricType,
          preferredWeightUnit: 'kg',
        ),
        '24:00',
      );
      expect(
        AppCalculators.formatDelta(
          latest,
          previous,
          run,
          preferredWeightUnit: 'kg',
        ),
        '-1:00',
      );
    });

    test('formats dates as "d MMM y" (e.g., "24 Dec 2026")', () {
      expect(AppFormatters.formatDate(DateTime(2026, 12, 24)), '24 Dec 2026');
    });

    test('formats history month headings with the year', () {
      expect(
        AppFormatters.formatMonthYear(DateTime(2026, 12, 24)),
        'December 2026',
      );
    });

    test('parses durations and formats back cleanly', () {
      expect(AppFormatters.parseDurationToSeconds('24:12'), 1452);
      expect(AppFormatters.parseDurationToSeconds('150'), 150);
      expect(AppFormatters.parseDurationToSeconds('1:02:03'), 3723);
      expect(AppFormatters.parseDurationToSeconds('bad'), isNull);
      expect(AppFormatters.formatDuration(1452), '24:12');
    });

    test('strictly parses and formats h:mm:ss durations', () {
      expect(AppFormatters.formatHms(1452), '0:24:12');
      expect(AppFormatters.formatHms(3930), '1:05:30');
      expect(AppFormatters.parseHmsToSeconds('0:24:12'), 1452);
      expect(AppFormatters.parseHmsToSeconds('1:05:30'), 3930);
      expect(AppFormatters.parseHmsToSeconds('24:12'), isNull);
      expect(AppFormatters.parseHmsToSeconds('1:2:03'), isNull);
      expect(AppFormatters.parseHmsToSeconds('0:00:60'), isNull);
      expect(AppFormatters.parseHmsToSeconds('0:60:00'), isNull);
      expect(AppFormatters.parseHmsToSeconds('-1:00:00'), isNull);
      expect(AppFormatters.parseHmsToSeconds('0:00:00'), isNull);
      expect(AppFormatters.parseHmsToSeconds(''), isNull);
    });

    test('computes Epley estimated 1RM', () {
      expect(AppCalculators.estimatedOneRepMax(100, 1), 100);
      expect(AppCalculators.estimatedOneRepMax(100, 6), closeTo(120, 0.01));
    });

    test('compares race time records with RecordType.fastestTime', () {
      const fiveK = Exercise(
        id: 'ex_5k',
        name: '5K Run',
        category: ExerciseCategory.cardio,
        recordType: RecordType.fastestTime,
      );
      final slower = PersonalRecord(
        id: '1',
        exerciseId: 'ex_5k',
        value: 1500,
        unit: 'sec',
        date: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      );
      final faster = PersonalRecord(
        id: '2',
        exerciseId: 'ex_5k',
        value: 1400,
        unit: 'sec',
        date: DateTime(2026, 12, 10),
        createdAt: DateTime(2026, 12, 10),
      );
      expect(
        AppCalculators.compareRecords(faster, slower, fiveK),
        greaterThan(0),
      );
    });

    test('normalizes time units before comparing fastest records', () {
      const fiveK = Exercise(
        id: 'ex_5k',
        name: '5K Run',
        category: ExerciseCategory.cardio,
        recordType: RecordType.fastestTime,
      );
      final inMinutes = PersonalRecord(
        id: 'in_minutes',
        exerciseId: 'ex_5k',
        value: 25,
        unit: 'min',
        date: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      );
      final inSeconds = PersonalRecord(
        id: 'in_seconds',
        exerciseId: 'ex_5k',
        value: 1500,
        unit: 'sec',
        date: DateTime(2026, 12, 2),
        createdAt: DateTime(2026, 12, 2),
      );

      expect(
        AppCalculators.findBestRecord([inSeconds, inMinutes], fiveK)?.id,
        'in_minutes',
      );
    });

    test('best-result logic: earliest date wins ties for all record types', () {
      const bench = Exercise(
        id: 'ex_bench',
        name: 'Bench',
        recordType: RecordType.weight,
      );
      final earlierBench = PersonalRecord(
        id: 'b_early',
        exerciseId: 'ex_bench',
        value: 100,
        unit: 'kg',
        date: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      );
      final laterBench = PersonalRecord(
        id: 'b_late',
        exerciseId: 'ex_bench',
        value: 100,
        unit: 'kg',
        date: DateTime(2026, 12, 15),
        createdAt: DateTime(2026, 12, 15),
      );
      expect(
        AppCalculators.findBestRecord([laterBench, earlierBench], bench)?.id,
        'b_early',
      );

      const plank = Exercise(
        id: 'ex_plank',
        name: 'Plank',
        recordType: RecordType.longestDuration,
      );
      final shortHold = PrEntry(
        id: 'p_short',
        exerciseId: 'ex_plank',
        value: 120,
        unit: 'sec',
        dateAchieved: DateTime(2026, 12, 1),
      );
      final longHoldEarlier = PrEntry(
        id: 'p_long_early',
        exerciseId: 'ex_plank',
        value: 180,
        unit: 'sec',
        dateAchieved: DateTime(2026, 12, 5),
      );
      final longHoldLater = PrEntry(
        id: 'p_long_late',
        exerciseId: 'ex_plank',
        value: 180,
        unit: 'sec',
        dateAchieved: DateTime(2026, 12, 20),
      );
      expect(
        AppCalculators.findBestPrEntry([
          shortHold,
          longHoldLater,
          longHoldEarlier,
        ], plank)?.id,
        'p_long_early',
      );

      const fiveK = Exercise(
        id: 'ex_5k',
        name: '5K Run',
        recordType: RecordType.fastestTime,
      );
      final tieLater = PrEntry(
        id: 'r_late',
        exerciseId: 'ex_5k',
        value: 1400,
        unit: 'sec',
        dateAchieved: DateTime(2026, 12, 12),
      );
      final tieEarlier = PrEntry(
        id: 'r_early',
        exerciseId: 'ex_5k',
        value: 1400,
        unit: 'sec',
        dateAchieved: DateTime(2026, 12, 2),
      );
      expect(
        AppCalculators.findBestPrEntry([tieLater, tieEarlier], fiveK)?.id,
        'r_early',
      );
    });

    test('selects best results using each record type direction and units', () {
      PersonalRecord record(
        String id,
        String exerciseId,
        double value,
        String unit,
      ) => PersonalRecord(
        id: id,
        exerciseId: exerciseId,
        value: value,
        unit: unit,
        date: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      );

      const weightExercise = Exercise(
        id: 'weight_best',
        name: 'Bench Press',
        recordType: RecordType.weight,
      );
      expect(
        AppCalculators.findBestRecord([
          record('weight_low', weightExercise.id, 100, 'kg'),
          record('weight_high', weightExercise.id, 120, 'kg'),
        ], weightExercise)?.id,
        'weight_high',
      );

      const repsExercise = Exercise(
        id: 'reps_best',
        name: 'Pull-Ups',
        recordType: RecordType.reps,
      );
      expect(
        AppCalculators.findBestRecord([
          record('reps_low', repsExercise.id, 8, 'reps'),
          record('reps_high', repsExercise.id, 12, 'reps'),
        ], repsExercise)?.id,
        'reps_high',
      );

      const fastestExercise = Exercise(
        id: 'fastest_best',
        name: '5K Run',
        recordType: RecordType.fastestTime,
      );
      expect(
        AppCalculators.findBestRecord([
          record('slower', fastestExercise.id, 25, 'min'),
          record('faster', fastestExercise.id, 1490, 'sec'),
        ], fastestExercise)?.id,
        'faster',
      );

      const durationExercise = Exercise(
        id: 'duration_best',
        name: 'Plank',
        recordType: RecordType.longestDuration,
      );
      expect(
        AppCalculators.findBestRecord([
          record('shorter', durationExercise.id, 120, 'sec'),
          record('longer', durationExercise.id, 180, 'sec'),
        ], durationExercise)?.id,
        'longer',
      );

      const distanceExercise = Exercise(
        id: 'distance_best',
        name: 'Run Distance',
        recordType: RecordType.distance,
      );
      expect(
        AppCalculators.findBestRecord([
          record('short_distance', distanceExercise.id, 5, 'km'),
          record('long_distance', distanceExercise.id, 4, 'mi'),
        ], distanceExercise)?.id,
        'long_distance',
      );
    });
  });

  group('Exercise serialization', () {
    test('round-trips all RecordType values via toMap and fromMap', () {
      for (final type in RecordType.values) {
        final original = Exercise(
          id: 'ex_${type.name}',
          name: 'Test ${type.label}',
          recordType: type,
          category: ExerciseCategory.cardio,
          isCustom: true,
          defaultUnit: type == RecordType.distance ? 'km' : null,
        );

        final map = original.toMap();
        final restored = Exercise.fromMap(map);

        expect(restored.id, original.id);
        expect(restored.name, original.name);
        expect(restored.recordType, type);
        expect(restored.category, original.category);
        expect(restored.isCustom, isTrue);
        expect(restored.defaultUnit, original.defaultUnit);
        expect(restored.lowerIsBetter, type == RecordType.fastestTime);
      }
    });

    test('fromMap supports legacy metricType + lowerIsBetter maps', () {
      final restored = Exercise.fromMap({
        'id': 'legacy_1',
        'name': '100m Sprint',
        'metricType': 'time',
        'lowerIsBetter': true,
      });
      expect(restored.recordType, RecordType.fastestTime);
      expect(restored.lowerIsBetter, isTrue);

      final hold = Exercise.fromMap({
        'id': 'legacy_2',
        'name': 'Dead Hang',
        'metricType': 'time',
        'lowerIsBetter': false,
      });
      expect(hold.recordType, RecordType.longestDuration);
      expect(hold.lowerIsBetter, isFalse);
    });
  });

  group('PrProvider', () {
    test('seeds defaults on first load and detects new best PR', () async {
      final storage = _InMemoryStorageService();
      final provider = PrProvider(storage);
      await provider.load();

      expect(provider.exercises, isNotEmpty);
      expect(provider.records, isNotEmpty);

      final isNewBest = await provider.addRecord(
        exerciseId: 'ex_bench_press',
        value: 120,
        reps: 1,
        unit: 'kg',
        date: DateTime.now(),
      );
      expect(isNewBest, isTrue);
      expect(provider.bestRecordForExercise('ex_bench_press')?.value, 120);
    });

    test('settings preferences roll back when persistence fails', () async {
      final provider = SettingsProvider(_FailingSettingsStorageService());
      await provider.load();

      await expectLater(
        provider.setThemeMode(ThemeMode.dark),
        throwsA(isA<StateError>()),
      );
      expect(provider.themeMode, ThemeMode.system);

      await expectLater(
        provider.setPreferredWeightUnit('lb'),
        throwsA(isA<StateError>()),
      );
      expect(provider.preferredWeightUnit, 'kg');
    });

    test('supports deleting and undoing a record', () async {
      final storage = _InMemoryStorageService();
      final provider = PrProvider(storage);
      await provider.load();
      final initialCount = provider.totalPrCount;
      final first = provider.records.first;

      final removed = await provider.deleteRecord(first.id);
      expect(removed, isNotNull);
      expect(provider.totalPrCount, initialCount - 1);

      await provider.restoreRecord(removed!);
      expect(provider.totalPrCount, initialCount);
    });

    test('exposes loading/error states and clears errors', () async {
      final provider = PrProvider(_FailingStorageService());
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isFalse);

      await provider.load();

      expect(provider.isLoaded, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, contains('Disk unavailable'));

      provider.clearError();
      expect(provider.hasError, isFalse);
      expect(provider.errorMessage, isNull);
    });

    test('reports record clearing persistence errors', () async {
      final storage = _FailingRecordWriteStorageService();
      await storage.setInitialized(true);
      final provider = PrProvider(storage);
      await provider.load();

      await provider.clearAllRecords();

      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, contains('Storage write failed'));
    });

    test('refreshes state from storage after mutations', () async {
      final storage = _InMemoryStorageService();
      final provider = PrProvider(storage);
      await provider.load();

      final added = await provider.addExercise(
        name: 'Front Squat',
        category: ExerciseCategory.legs,
        recordType: RecordType.weight,
      );
      expect(provider.exerciseById(added.id), isNotNull);
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isFalse);

      final updated = added.copyWith(name: 'Paused Front Squat');
      await provider.updateExercise(updated);
      expect(provider.exerciseById(added.id)?.name, 'Paused Front Squat');
    });

    test('filters history by exercise name and record type', () async {
      final storage = _InMemoryStorageService();
      const bench = Exercise(
        id: 'bench_filter',
        name: 'Barbell Bench Press',
        recordType: RecordType.weight,
      );
      const run = Exercise(
        id: 'run_filter',
        name: '5K Run',
        recordType: RecordType.fastestTime,
      );
      await storage.saveExercises([bench, run]);
      await storage.saveRecords([
        PersonalRecord(
          id: 'bench_record',
          exerciseId: bench.id,
          value: 100,
          unit: 'kg',
          date: DateTime(2026, 12, 20),
          createdAt: DateTime(2026, 12, 20),
        ),
        PersonalRecord(
          id: 'run_record',
          exerciseId: run.id,
          value: 1500,
          unit: 'sec',
          date: DateTime(2026, 12, 21),
          createdAt: DateTime(2026, 12, 21),
        ),
      ]);
      await storage.setInitialized(true);

      final provider = PrProvider(storage);
      await provider.load();

      expect(
        provider.getSortedHistory(query: 'bench').map((record) => record.id),
        ['bench_record'],
      );
      expect(
        provider
            .getSortedHistory(recordTypes: {RecordType.fastestTime})
            .map((record) => record.id),
        ['run_record'],
      );
      expect(
        provider
            .getSortedHistory(
              query: 'bench',
              recordTypes: {RecordType.fastestTime},
            )
            .map((record) => record.id),
        isEmpty,
      );
    });
  });

  testWidgets(
    'exercise details show the best PR and all entries newest first',
    (tester) async {
      final storage = _InMemoryStorageService();
      const exercise = Exercise(
        id: 'ex_detail_test',
        name: 'Detail Test Lift',
        recordType: RecordType.weight,
      );
      final records = [
        PersonalRecord(
          id: 'oldest',
          exerciseId: exercise.id,
          value: 150,
          unit: 'kg',
          date: DateTime(2026, 12, 1),
          createdAt: DateTime(2026, 12, 1),
        ),
        PersonalRecord(
          id: 'newest',
          exerciseId: exercise.id,
          value: 120,
          unit: 'kg',
          date: DateTime(2026, 12, 20),
          createdAt: DateTime(2026, 12, 20),
        ),
        PersonalRecord(
          id: 'middle',
          exerciseId: exercise.id,
          value: 130,
          unit: 'kg',
          date: DateTime(2026, 12, 10),
          createdAt: DateTime(2026, 12, 10),
        ),
      ];
      await storage.saveExercises([exercise]);
      await storage.saveRecords(records);
      await storage.setInitialized(true);

      final prProvider = PrProvider(storage);
      await prProvider.load();
      final settingsProvider = SettingsProvider(storage);
      await settingsProvider.load();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PrProvider>.value(value: prProvider),
            ChangeNotifierProvider<SettingsProvider>.value(
              value: settingsProvider,
            ),
          ],
          child: MaterialApp(
            home: ExerciseDetailScreen(exerciseId: exercise.id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Current Personal Record'), findsOneWidget);
      expect(find.text('150 kg'), findsWidgets);
      final progressChart = tester.widget<LineChart>(find.byType(LineChart));
      expect(progressChart.data.lineBarsData.single.spots, hasLength(3));
      final displayedIds = tester
          .widgetList<HistoryTile>(find.byType(HistoryTile))
          .map((tile) => tile.record.id)
          .toList();
      expect(displayedIds.first, 'newest');
      expect(
        prProvider.getSortedHistory().map((record) => record.id).toList(),
        ['newest', 'middle', 'oldest'],
      );

      final middleRecordTile = find.byWidgetPredicate(
        (widget) => widget is HistoryTile && widget.record.id == 'middle',
      );
      await tester.scrollUntilVisible(
        middleRecordTile,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(middleRecordTile);
      await tester.pumpAndSettle();
      expect(find.text('Edit PR'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller
            ?.text,
        '130',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      final recordMenu = find.descendant(
        of: find.byType(HistoryTile).first,
        matching: find.byTooltip('Record actions'),
      );
      await tester.ensureVisible(recordMenu);
      await tester.tap(recordMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('Delete Record?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(prProvider.recordsForExercise(exercise.id), hasLength(3));

      await tester.tap(recordMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('Delete Record?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(prProvider.recordsForExercise(exercise.id), hasLength(2));

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(prProvider.recordsForExercise(exercise.id), hasLength(3));
    },
  );

  group('AppValidators', () {
    test('rejects empty, zero, negative, and badly formatted values', () {
      expect(AppValidators.validateWeight(''), isNotNull);
      expect(AppValidators.validateWeight('0'), isNotNull);
      expect(AppValidators.validateWeight('-50'), isNotNull);
      expect(AppValidators.validateWeight('12.3.4'), isNotNull);
      expect(AppValidators.validateWeight('abc'), isNotNull);
      expect(AppValidators.validateWeight('82.5'), isNull);

      expect(AppValidators.validateReps(''), isNotNull);
      expect(AppValidators.validateReps('0'), isNotNull);
      expect(AppValidators.validateReps('-3'), isNotNull);
      expect(AppValidators.validateReps('4.5'), isNotNull);
      expect(AppValidators.validateReps('12'), isNull);
      expect(AppValidators.validateReps('', optional: true), isNull);

      expect(AppValidators.validateDistanceKm(''), isNotNull);
      expect(AppValidators.validateDistanceKm('0'), isNotNull);
      expect(AppValidators.validateDistanceKm('-5'), isNotNull);
      expect(AppValidators.validateDistanceKm('5..0'), isNotNull);
      expect(AppValidators.validateDistanceKm('10.25'), isNull);

      expect(AppValidators.validateTimeHms(''), isNotNull);
      expect(AppValidators.validateTimeHms('0:00:00'), isNotNull);
      expect(AppValidators.validateTimeHms('-0:10:00'), isNotNull);
      expect(AppValidators.validateTimeHms('24:12'), isNotNull);
      expect(AppValidators.validateTimeHms('0:60:00'), isNotNull);
      expect(AppValidators.validateTimeHms('0:24:12'), isNull);
    });

    test('rejects future dates and allows today or past dates', () {
      final now = DateTime(2026, 12, 29, 14, 0);
      expect(
        AppValidators.validateDateNotFuture(DateTime(2026, 12, 30), now: now),
        isNotNull,
      );
      expect(
        AppValidators.validateDateNotFuture(DateTime(2026, 12, 29), now: now),
        isNull,
      );
      expect(
        AppValidators.validateDateNotFuture(DateTime(2026, 12, 1), now: now),
        isNull,
      );
    });

    test('rejects empty and duplicate exercise names case-insensitively', () {
      final existing = ['Barbell Bench Press', 'Pull-Ups'];
      expect(
        AppValidators.validateExerciseName('   ', existingNames: existing),
        isNotNull,
      );
      expect(
        AppValidators.validateExerciseName(
          '  barbell bench press ',
          existingNames: existing,
        ),
        isNotNull,
      );
      expect(
        AppValidators.validateExerciseName(
          'Barbell Bench Press',
          existingNames: existing,
          currentName: 'Barbell Bench Press',
        ),
        isNull,
      );
      expect(
        AppValidators.validateExerciseName(
          'Incline Bench Press',
          existingNames: existing,
        ),
        isNull,
      );
    });
  });

  group('AppTheme', () {
    test(
      'defines Material 3 light/dark themes and defaults to system mode',
      () {
        expect(AppTheme.defaultThemeMode, ThemeMode.system);
        expect(AppTheme.lightTheme.useMaterial3, isTrue);
        expect(AppTheme.darkTheme.useMaterial3, isTrue);
        expect(AppTheme.lightTheme.brightness, Brightness.light);
        expect(AppTheme.darkTheme.brightness, Brightness.dark);
        expect(AppTheme.lightTheme.textTheme.headlineSmall?.fontSize, 22);
        expect(AppTheme.darkTheme.textTheme.headlineSmall?.fontSize, 22);
        expect(AppTheme.lightTheme.textTheme.bodyMedium?.fontSize, 14);
        expect(AppTheme.darkTheme.textTheme.bodyMedium?.fontSize, 14);
      },
    );
  });

  testWidgets('PR Book renders dashboard and navigates across tabs', (
    WidgetTester tester,
  ) async {
    final storage = _InMemoryStorageService();
    await tester.pumpWidget(PrBookApp(storageService: storage));
    await tester.pumpAndSettle();

    expect(find.text('PR Book'), findsOneWidget);
    expect(find.text('Best Personal Records'), findsOneWidget);
    expect(find.text('Log PR'), findsOneWidget);

    final navBar = find.byType(NavigationBar);

    expect(
      find.descendant(of: navBar, matching: find.text('Records')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navBar, matching: find.text('History')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navBar, matching: find.text('Settings')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('History')),
    );
    await tester.pumpAndSettle();
    expect(find.text('History'), findsWidgets);

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('Settings')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('kg'), findsOneWidget);

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('Records')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log PR'));
    await tester.pumpAndSettle();
    expect(find.text('Log Personal Record'), findsOneWidget);
  });

  testWidgets('Empty Records screen shows "Add your first record" button', (
    WidgetTester tester,
  ) async {
    final storage = _InMemoryStorageService();
    await storage.setInitialized(true);
    await tester.pumpWidget(PrBookApp(storageService: storage));
    await tester.pumpAndSettle();

    expect(find.text('Start your PR Book'), findsOneWidget);
    expect(find.text('Add your first record'), findsOneWidget);

    await tester.ensureVisible(find.text('Add your first record'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add your first record'));
    await tester.pumpAndSettle();
    expect(find.text('Log Personal Record'), findsOneWidget);
    expect(find.text('Create new exercise'), findsOneWidget);
  });

  testWidgets('LogPrScreen creates a new exercise inline and selects it', (
    WidgetTester tester,
  ) async {
    final storage = _InMemoryStorageService();
    await tester.pumpWidget(PrBookApp(storageService: storage));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log PR'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create new exercise'));
    await tester.pumpAndSettle();
    expect(find.text('New Exercise'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Exercise name'),
      'Bulgarian Split Squat',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Bulgarian Split Squat'), findsWidgets);
  });

  testWidgets('Add Record form validates and saves a weight entry', (
    WidgetTester tester,
  ) async {
    final storage = _InMemoryStorageService();
    const exercise = Exercise(
      id: 'add_weight_form',
      name: 'Form Bench Press',
      recordType: RecordType.weight,
    );
    await storage.saveExercises([exercise]);
    await storage.setInitialized(true);

    final prProvider = await _openAddRecordForm(tester, storage, exercise.id);

    expect(find.text('Weight (kg)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Save Personal Record'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Save Personal Record'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a weight value.'), findsOneWidget);
    expect(prProvider.records, isEmpty);

    await tester.scrollUntilVisible(
      find.text('lb'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('lb'));
    await tester.pumpAndSettle();
    final weightField = find.widgetWithText(TextFormField, 'Weight (lb)');
    await tester.scrollUntilVisible(
      weightField,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(weightField, '225');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final repsField = find.widgetWithText(
      TextFormField,
      'Reps (optional, whole number)',
    );
    await tester.scrollUntilVisible(
      repsField,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(repsField, '5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final notesField = find.widgetWithText(TextFormField, 'Notes (optional)');
    await tester.scrollUntilVisible(
      notesField,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(notesField, 'Paused reps');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Personal Record'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Personal Record'));
    await tester.pumpAndSettle();

    expect(find.text('Congratulations!'), findsOneWidget);
    expect(prProvider.records, hasLength(1));
    final savedRecord = prProvider.records.single;
    expect(savedRecord.value, 225);
    expect(savedRecord.unit, 'lb');
    expect(savedRecord.reps, 5);
    expect(savedRecord.notes, 'Paused reps');
  });

  testWidgets('Add Record form saves h:mm:ss for a fastest-time exercise', (
    WidgetTester tester,
  ) async {
    final storage = _InMemoryStorageService();
    const exercise = Exercise(
      id: 'add_time_form',
      name: 'Form 5K Run',
      category: ExerciseCategory.cardio,
      recordType: RecordType.fastestTime,
    );
    await storage.saveExercises([exercise]);
    await storage.setInitialized(true);

    final prProvider = await _openAddRecordForm(tester, storage, exercise.id);

    expect(find.text('Fastest time (h:mm:ss)'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '0:24:12');
    await tester.scrollUntilVisible(
      find.text('Save Personal Record'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Save Personal Record'));
    await tester.pumpAndSettle();

    expect(find.text('Congratulations!'), findsOneWidget);
    expect(prProvider.records, hasLength(1));
    expect(prProvider.records.single.value, 1452);
    expect(prProvider.records.single.unit, 'sec');
  });

  testWidgets('editing a minute-based time record normalizes it to seconds', (
    WidgetTester tester,
  ) async {
    final storage = _InMemoryStorageService();
    const exercise = Exercise(
      id: 'edit_time_form',
      name: 'Minute-Based Run',
      recordType: RecordType.fastestTime,
    );
    final record = PersonalRecord(
      id: 'minute_record',
      exerciseId: exercise.id,
      value: 25,
      unit: 'min',
      date: DateTime(2026, 12, 20),
      createdAt: DateTime(2026, 12, 20),
    );
    await storage.saveExercises([exercise]);
    await storage.saveRecords([record]);
    await storage.setInitialized(true);

    final prProvider = await _openAddRecordForm(
      tester,
      storage,
      exercise.id,
      existingRecord: record,
    );

    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller
          ?.text,
      '0:25:00',
    );
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(prProvider.records.single.value, 1500);
    expect(prProvider.records.single.unit, 'sec');
  });

  testWidgets('shows congratulations after saving a new best', (
    WidgetTester tester,
  ) async {
    final storage = _InMemoryStorageService();
    const exercise = Exercise(
      id: 'ex_congrats',
      name: 'Congratulations Test Lift',
      recordType: RecordType.weight,
    );
    await storage.saveExercises([exercise]);
    await storage.saveRecords([
      PersonalRecord(
        id: 'previous-best',
        exerciseId: exercise.id,
        value: 100,
        unit: 'kg',
        date: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      ),
    ]);
    await storage.setInitialized(true);

    final prProvider = PrProvider(storage);
    await prProvider.load();
    final settingsProvider = SettingsProvider(storage);
    await settingsProvider.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PrProvider>.value(value: prProvider),
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            LogPrScreen(initialExerciseId: exercise.id),
                      ),
                    );
                  },
                  child: const Text('Open logger'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open logger'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '110');
    await tester.scrollUntilVisible(
      find.text('Save Personal Record'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Save Personal Record'));
    await tester.pumpAndSettle();

    expect(find.text('Congratulations!'), findsOneWidget);
    expect(
      find.text('You set a new personal record for ${exercise.name}.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Awesome!'));
    await tester.pumpAndSettle();
    expect(prProvider.bestRecordForExercise(exercise.id)?.value, 110);
    expect(find.text('Open logger'), findsOneWidget);
  });
}
