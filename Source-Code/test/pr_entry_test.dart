import 'package:flutter_test/flutter_test.dart';
import 'package:pr_book/models/pr_entry.dart';

void main() {
  group('PrEntry', () {
    test('normalizes lb weight to kg on creation', () {
      final entry = PrEntry.normalized(
        id: 'pr_1',
        exerciseId: 'ex_bench',
        value: 220.46226218,
        unit: 'lb',
        dateAchieved: DateTime(2026, 12, 20),
        notes: '  Paused bench  ',
      );

      expect(entry.unit, 'kg');
      expect(entry.value, closeTo(100.0, 0.0001));
      expect(entry.weightIn('lb'), closeTo(220.46, 0.05));
      expect(entry.notes, 'Paused bench');
    });

    test('normalizes time units to seconds', () {
      final fromMinutes = PrEntry.normalized(
        id: 'pr_2',
        exerciseId: 'ex_plank',
        value: 2.5,
        unit: 'min',
        dateAchieved: DateTime(2026, 12, 21),
      );
      expect(fromMinutes.unit, 'sec');
      expect(fromMinutes.value, 150.0);
      expect(fromMinutes.asDuration, const Duration(seconds: 150));

      final fromHours = PrEntry.normalized(
        id: 'pr_3',
        exerciseId: 'ex_endurance',
        value: 1.5,
        unit: 'hr',
        dateAchieved: DateTime(2026, 12, 21),
      );
      expect(fromHours.unit, 'sec');
      expect(fromHours.value, 5400.0);
    });

    test('round-trips via toMap and fromMap', () {
      final original = PrEntry(
        id: 'pr_4',
        exerciseId: 'ex_squat',
        value: 140,
        unit: 'kg',
        dateAchieved: DateTime(2026, 12, 25),
        notes: 'New PR',
      );

      final map = original.toMap();
      final restored = PrEntry.fromMap(map);

      expect(restored.id, original.id);
      expect(restored.exerciseId, original.exerciseId);
      expect(restored.value, original.value);
      expect(restored.unit, 'kg');
      expect(restored.dateAchieved, original.dateAchieved);
      expect(restored.notes, 'New PR');
    });

    test('fromMap converts legacy lb and date keys', () {
      final restored = PrEntry.fromMap({
        'id': 'pr_5',
        'exerciseId': 'ex_deadlift',
        'value': 315,
        'unit': 'lbs',
        'date': '2026-12-28T00:00:00.000',
        'notes': '',
      });

      expect(restored.unit, 'kg');
      expect(restored.value, closeTo(142.88, 0.05));
      expect(restored.dateAchieved, DateTime(2026, 12, 28));
      expect(restored.notes, isNull);
    });
  });
}
