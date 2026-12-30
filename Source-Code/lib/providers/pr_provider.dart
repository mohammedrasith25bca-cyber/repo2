import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../services/storage_service.dart';
import '../utils/calculators.dart';
import '../utils/constants.dart';
import '../utils/id_generator.dart';
import '../utils/validators.dart';

/// Summary snapshot for an exercise's current best personal record.
class ExercisePrSummary {
  const ExercisePrSummary({
    required this.exercise,
    this.bestRecord,
    required this.totalEntries,
    this.previousRecord,
  });

  final Exercise exercise;
  final PersonalRecord? bestRecord;
  final PersonalRecord? previousRecord;
  final int totalEntries;
}

/// Manages exercises and personal record entries with offline persistence,
/// explicit loading/error states, and storage refreshes after every mutation.
class PrProvider extends ChangeNotifier {
  PrProvider(this._storage);

  final StorageService _storage;

  List<Exercise> _exercises = [];
  List<PersonalRecord> _records = [];
  bool _isLoaded = false;
  bool _isLoading = false;
  String? _errorMessage;

  // Dashboard / list filters
  ExerciseCategory? _selectedCategory;
  String _searchQuery = '';

  List<Exercise> get exercises => List.unmodifiable(_exercises);
  List<PersonalRecord> get records => List.unmodifiable(_records);
  bool get isLoaded => _isLoaded;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasError => _errorMessage != null;
  ExerciseCategory? get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;

  int get totalPrCount => _records.length;

  int get trackedExerciseCount {
    final ids = _records.map((r) => r.exerciseId).toSet();
    return ids.length;
  }

  int get prsThisMonthCount {
    final now = DateTime.now();
    return _records
        .where((r) => r.date.year == now.year && r.date.month == now.month)
        .length;
  }

  PersonalRecord? get latestRecord {
    if (_records.isEmpty) return null;
    final sorted = [..._records]
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
      });
    return sorted.first;
  }

  /// Clears any active error message and notifies listeners.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  /// Initializes exercises and records from local storage, seeding defaults once.
  Future<void> load() async {
    _beginLoading();
    try {
      final initialized = await _storage.hasInitialized();
      if (!initialized) {
        final seededExercises = List<Exercise>.from(
          AppConstants.defaultExercises,
        );
        final seededRecords = AppConstants.buildSampleRecords();
        await _storage.saveExercises(seededExercises);
        await _storage.saveRecords(seededRecords);
        await _storage.setInitialized(true);
      } else {
        final storedExercises = await _storage.loadExercises();
        if (storedExercises.isEmpty) {
          await _storage.saveExercises(
            List<Exercise>.from(AppConstants.defaultExercises),
          );
        }
      }
      await _refreshFromStorage();
    } catch (error) {
      _errorMessage = 'Failed to load PR data: $error';
    } finally {
      _isLoaded = true;
      _endLoading();
    }
  }

  /// Explicitly reloads exercises and records from storage.
  Future<void> refresh() async {
    _beginLoading();
    try {
      await _refreshFromStorage();
    } catch (error) {
      _errorMessage = 'Failed to refresh PR data: $error';
    } finally {
      _endLoading();
    }
  }

  Future<void> _refreshFromStorage() async {
    final loadedExercises = await _storage.loadExercises();
    final loadedRecords = await _storage.loadRecords();
    _exercises = loadedExercises;
    _records = loadedRecords;
  }

  void _beginLoading() {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
  }

  void _endLoading() {
    _isLoading = false;
    notifyListeners();
  }

  void setCategoryFilter(ExerciseCategory? category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    final trimmed = query.trim();
    if (_searchQuery == trimmed) return;
    _searchQuery = trimmed;
    notifyListeners();
  }

  void clearFilters() {
    if (_selectedCategory == null && _searchQuery.isEmpty) return;
    _selectedCategory = null;
    _searchQuery = '';
    notifyListeners();
  }

  Exercise? exerciseById(String id) {
    for (final ex in _exercises) {
      if (ex.id == id) return ex;
    }
    return null;
  }

  /// Returns all records for [exerciseId], sorted newest first.
  List<PersonalRecord> recordsForExercise(String exerciseId) {
    final list = _records.where((r) => r.exerciseId == exerciseId).toList()
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
      });
    return list;
  }

  /// Returns records for [exerciseId], sorted oldest first (for charts).
  List<PersonalRecord> chronologicalRecordsForExercise(String exerciseId) {
    final list = _records.where((r) => r.exerciseId == exerciseId).toList()
      ..sort((a, b) {
        final cmp = a.date.compareTo(b.date);
        return cmp != 0 ? cmp : a.createdAt.compareTo(b.createdAt);
      });
    return list;
  }

  /// Returns the current best record for [exerciseId], if any.
  PersonalRecord? bestRecordForExercise(
    String exerciseId, {
    String preferredWeightUnit = 'kg',
  }) {
    final exercise = exerciseById(exerciseId);
    if (exercise == null) return null;
    return AppCalculators.findBestRecord(
      recordsForExercise(exerciseId),
      exercise,
      preferredWeightUnit: preferredWeightUnit,
    );
  }

  /// Builds filtered summaries for the Records screen feed.
  ///
  /// When [includeUnlogged] is `true`, exercises with no PR entries yet are
  /// also included (sorted alphabetically after exercises that have records).
  List<ExercisePrSummary> getFilteredSummaries({
    String preferredWeightUnit = 'kg',
    bool includeUnlogged = false,
  }) {
    final query = _searchQuery.toLowerCase();
    final summaries = <ExercisePrSummary>[];

    for (final exercise in _exercises) {
      if (_selectedCategory != null && exercise.category != _selectedCategory) {
        continue;
      }
      if (query.isNotEmpty &&
          !exercise.name.toLowerCase().contains(query) &&
          !exercise.category.label.toLowerCase().contains(query)) {
        continue;
      }

      final entries = recordsForExercise(exercise.id);
      if (entries.isEmpty) {
        if (includeUnlogged) {
          summaries.add(ExercisePrSummary(exercise: exercise, totalEntries: 0));
        }
        continue;
      }

      final best = bestRecordForExercise(
        exercise.id,
        preferredWeightUnit: preferredWeightUnit,
      )!;

      PersonalRecord? previous;
      final otherEntries = entries.where((e) => e.id != best.id).toList();
      if (otherEntries.isNotEmpty) {
        previous = otherEntries.first;
      }

      summaries.add(
        ExercisePrSummary(
          exercise: exercise,
          bestRecord: best,
          previousRecord: previous,
          totalEntries: entries.length,
        ),
      );
    }

    // Logged exercises sorted by most recent best PR date, followed by
    // unlogged exercises sorted alphabetically.
    summaries.sort((a, b) {
      final aBest = a.bestRecord;
      final bBest = b.bestRecord;
      if (aBest != null && bBest != null) {
        return bBest.date.compareTo(aBest.date);
      }
      if (aBest != null) return -1;
      if (bBest != null) return 1;
      return a.exercise.name.toLowerCase().compareTo(
        b.exercise.name.toLowerCase(),
      );
    });
    return summaries;
  }

  /// Returns filtered exercises for the Exercise Library tab.
  List<Exercise> getFilteredExercises({
    ExerciseCategory? category,
    String query = '',
  }) {
    final q = query.trim().toLowerCase();
    return _exercises.where((ex) {
        if (category != null && ex.category != category) return false;
        if (q.isNotEmpty &&
            !ex.name.toLowerCase().contains(q) &&
            !ex.category.label.toLowerCase().contains(q)) {
          return false;
        }
        return true;
      }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// All records sorted newest first, optionally filtered by exercise name,
  /// category, notes, and record type.
  List<PersonalRecord> getSortedHistory({
    String query = '',
    Set<RecordType>? recordTypes,
    RecordType? recordType,
  }) {
    final q = query.trim().toLowerCase();
    final selectedTypes =
        recordTypes ?? (recordType == null ? null : {recordType});
    final filtered =
        _records.where((record) {
          final ex = exerciseById(record.exerciseId);
          if (ex == null) return false;
          if (selectedTypes != null &&
              selectedTypes.isNotEmpty &&
              !selectedTypes.contains(ex.recordType)) {
            return false;
          }
          if (q.isEmpty) return true;
          final nameMatches = ex.name.toLowerCase().contains(q);
          final categoryMatches = ex.category.label.toLowerCase().contains(q);
          final notesMatches = record.notes?.toLowerCase().contains(q) ?? false;
          return nameMatches || categoryMatches || notesMatches;
        }).toList()..sort((a, b) {
          final cmp = b.date.compareTo(a.date);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
    return filtered;
  }

  /// Adds a new PR, refreshes from storage, and returns true if it beat the
  /// previous best for its exercise.
  Future<bool> addRecord({
    required String exerciseId,
    required double value,
    required String unit,
    required DateTime date,
    int? reps,
    String? notes,
    String preferredWeightUnit = 'kg',
  }) async {
    _beginLoading();
    try {
      final dateError = AppValidators.validateDateNotFuture(date);
      if (dateError != null) {
        _errorMessage = dateError;
        return false;
      }
      if (!value.isFinite || value <= 0) {
        _errorMessage = 'Value must be a finite number greater than zero.';
        return false;
      }
      if (reps != null && reps <= 0) {
        _errorMessage = 'Reps must be greater than zero.';
        return false;
      }

      final exercise = exerciseById(exerciseId);
      final previousBest = bestRecordForExercise(
        exerciseId,
        preferredWeightUnit: preferredWeightUnit,
      );

      final record = PersonalRecord(
        id: IdGenerator.next(prefix: 'pr'),
        exerciseId: exerciseId,
        value: value,
        reps: reps,
        unit: unit,
        date: DateTime(date.year, date.month, date.day),
        createdAt: DateTime.now(),
        notes: (notes != null && notes.trim().isNotEmpty) ? notes.trim() : null,
      );

      await _storage.saveRecords([..._records, record]);
      await _refreshFromStorage();

      if (exercise == null) return false;
      if (previousBest == null) return true;
      return AppCalculators.compareRecords(
            record,
            previousBest,
            exercise,
            preferredWeightUnit: preferredWeightUnit,
          ) >
          0;
    } catch (error) {
      _errorMessage = 'Failed to add personal record: $error';
      return false;
    } finally {
      _endLoading();
    }
  }

  /// Updates an existing personal record and refreshes from storage.
  Future<void> updateRecord(PersonalRecord updated) async {
    final idx = _records.indexWhere((r) => r.id == updated.id);
    if (idx == -1) return;

    _beginLoading();
    try {
      final dateError = AppValidators.validateDateNotFuture(updated.date);
      if (dateError != null) {
        _errorMessage = dateError;
        return;
      }
      if (!updated.value.isFinite || updated.value <= 0) {
        _errorMessage = 'Value must be a finite number greater than zero.';
        return;
      }
      if (updated.reps != null && updated.reps! <= 0) {
        _errorMessage = 'Reps must be greater than zero.';
        return;
      }

      final copy = [..._records];
      copy[idx] = updated;
      await _storage.saveRecords(copy);
      await _refreshFromStorage();
    } catch (error) {
      _errorMessage = 'Failed to update personal record: $error';
    } finally {
      _endLoading();
    }
  }

  /// Deletes a record, refreshes from storage, and returns it for Undo support.
  Future<PersonalRecord?> deleteRecord(String recordId) async {
    final idx = _records.indexWhere((r) => r.id == recordId);
    if (idx == -1) return null;

    _beginLoading();
    try {
      final removed = _records[idx];
      final copy = [..._records]..removeAt(idx);
      await _storage.saveRecords(copy);
      await _refreshFromStorage();
      return removed;
    } catch (error) {
      _errorMessage = 'Failed to delete personal record: $error';
      return null;
    } finally {
      _endLoading();
    }
  }

  /// Re-inserts a previously removed record and refreshes from storage.
  Future<void> restoreRecord(PersonalRecord record) async {
    if (_records.any((r) => r.id == record.id)) return;

    _beginLoading();
    try {
      await _storage.saveRecords([..._records, record]);
      await _refreshFromStorage();
    } catch (error) {
      _errorMessage = 'Failed to restore personal record: $error';
    } finally {
      _endLoading();
    }
  }

  /// Creates and persists a new custom exercise, then refreshes from storage.
  Future<Exercise> addExercise({
    required String name,
    required ExerciseCategory category,
    required RecordType recordType,
    String? defaultUnit,
  }) async {
    _beginLoading();
    try {
      final nameError = AppValidators.validateExerciseName(
        name,
        existingNames: _exercises.map((e) => e.name),
      );
      if (nameError != null) {
        _errorMessage = nameError;
        throw ArgumentError(nameError);
      }

      final exercise = Exercise(
        id: IdGenerator.next(prefix: 'ex'),
        name: name.trim(),
        category: category,
        recordType: recordType,
        isCustom: true,
        defaultUnit: defaultUnit,
      );
      await _storage.saveExercises([..._exercises, exercise]);
      await _refreshFromStorage();
      return exercise;
    } catch (error) {
      _errorMessage = 'Failed to add exercise: $error';
      rethrow;
    } finally {
      _endLoading();
    }
  }

  /// Updates an existing exercise and refreshes from storage.
  Future<void> updateExercise(Exercise updated) async {
    final idx = _exercises.indexWhere((e) => e.id == updated.id);
    if (idx == -1) return;

    _beginLoading();
    try {
      final nameError = AppValidators.validateExerciseName(
        updated.name,
        existingNames: _exercises
            .where((e) => e.id != updated.id)
            .map((e) => e.name),
      );
      if (nameError != null) {
        _errorMessage = nameError;
        return;
      }

      final copy = [..._exercises];
      copy[idx] = updated;
      await _storage.saveExercises(copy);
      await _refreshFromStorage();
    } catch (error) {
      _errorMessage = 'Failed to update exercise: $error';
    } finally {
      _endLoading();
    }
  }

  /// Deletes a custom exercise and its associated records, then refreshes.
  Future<void> deleteExercise(String exerciseId) async {
    _beginLoading();
    try {
      final nextExercises = _exercises
          .where((e) => e.id != exerciseId)
          .toList();
      final nextRecords = _records
          .where((r) => r.exerciseId != exerciseId)
          .toList();
      await _storage.saveExercises(nextExercises);
      await _storage.saveRecords(nextRecords);
      await _refreshFromStorage();
    } catch (error) {
      _errorMessage = 'Failed to delete exercise: $error';
    } finally {
      _endLoading();
    }
  }

  /// Clears all logged personal records (keeps exercises) and refreshes.
  Future<void> clearAllRecords() async {
    _beginLoading();
    try {
      await _storage.saveRecords([]);
      await _refreshFromStorage();
    } catch (error) {
      _errorMessage = 'Failed to clear personal records: $error';
    } finally {
      _endLoading();
    }
  }

  /// Replaces records with realistic starter sample data and refreshes.
  Future<void> loadSampleData() async {
    _beginLoading();
    try {
      final existingIds = _exercises.map((e) => e.id).toSet();
      final missingDefaults = AppConstants.defaultExercises
          .where((e) => !existingIds.contains(e.id))
          .toList();
      if (missingDefaults.isNotEmpty) {
        await _storage.saveExercises([..._exercises, ...missingDefaults]);
      }

      await _storage.saveRecords(AppConstants.buildSampleRecords());
      await _refreshFromStorage();
    } catch (error) {
      _errorMessage = 'Failed to load sample data: $error';
    } finally {
      _endLoading();
    }
  }

  /// Produces a pretty-printed JSON export of exercises and records.
  String exportAsJson() {
    final payload = {
      'app': AppConstants.appName,
      'exportedAt': DateTime.now().toIso8601String(),
      'exercises': _exercises.map((e) => e.toJson()).toList(),
      'records': _records.map((r) => r.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }
}
