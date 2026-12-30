import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/exercise.dart';
import '../models/pr_entry.dart';

/// Exception thrown when a [DatabaseService] validation or SQLite operation fails.
class DatabaseServiceException implements Exception {
  const DatabaseServiceException(
    this.message, {
    this.cause,
    this.stackTrace,
  });

  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() {
    if (cause == null) return 'DatabaseServiceException: $message';
    return 'DatabaseServiceException: $message (cause: $cause)';
  }
}

/// SQLite persistence layer for PR Book using `sqflite`.
///
/// Creates two relational tables:
/// - `exercises`
/// - `pr_entries` with `FOREIGN KEY (exerciseId) REFERENCES exercises(id) ON DELETE CASCADE`
class DatabaseService {
  DatabaseService({
    String databaseName = defaultDatabaseName,
    DatabaseFactory? databaseFactoryOverride,
  })  : _databaseName = databaseName,
        _databaseFactory = databaseFactoryOverride;

  /// Shared default instance for app code.
  static final DatabaseService instance = DatabaseService();

  static const String defaultDatabaseName = 'pr_book.db';
  static const int databaseVersion = 1;

  static const String tableExercises = 'exercises';
  static const String tablePrEntries = 'pr_entries';

  final String _databaseName;
  final DatabaseFactory? _databaseFactory;
  Database? _database;

  /// Returns the opened database, initializing it lazily on first access.
  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;
    final opened = await _openDatabase();
    _database = opened;
    return opened;
  }

  Future<Database> _openDatabase() async {
    return _guard('open database', () async {
      final factory = _databaseFactory ?? databaseFactory;
      final String path;
      if (_databaseName == inMemoryDatabasePath) {
        path = inMemoryDatabasePath;
      } else {
        final dbDir = await factory.getDatabasesPath();
        path = p.join(dbDir, _databaseName);
      }

      return factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: databaseVersion,
          onConfigure: _onConfigure,
          onCreate: _onCreate,
        ),
      );
    });
  }

  /// Required by SQLite to enforce foreign key constraints and ON DELETE CASCADE.
  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableExercises (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        recordType TEXT NOT NULL,
        category TEXT NOT NULL,
        isCustom INTEGER NOT NULL DEFAULT 0,
        defaultUnit TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE $tablePrEntries (
        id TEXT PRIMARY KEY,
        exerciseId TEXT NOT NULL,
        value REAL NOT NULL,
        unit TEXT NOT NULL,
        dateAchieved TEXT NOT NULL,
        notes TEXT,
        FOREIGN KEY (exerciseId) REFERENCES $tableExercises (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_pr_entries_exercise_id ON $tablePrEntries (exerciseId)',
    );
    await db.execute(
      'CREATE INDEX idx_pr_entries_date ON $tablePrEntries (dateAchieved DESC)',
    );
  }

  // ---------------------------------------------------------------------------
  // Validation & error-handling helpers
  // ---------------------------------------------------------------------------

  Future<T> _guard<T>(String action, Future<T> Function() operation) async {
    try {
      return await operation();
    } on DatabaseServiceException {
      rethrow;
    } on DatabaseException catch (error, stackTrace) {
      final detail = _friendlyDatabaseError(error);
      throw DatabaseServiceException(
        'Failed to $action: $detail',
        cause: error,
        stackTrace: stackTrace,
      );
    } catch (error, stackTrace) {
      throw DatabaseServiceException(
        'Unexpected error while trying to $action.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  String _friendlyDatabaseError(DatabaseException error) {
    final msg = error.toString();
    if (error.isUniqueConstraintError() ||
        msg.contains('UNIQUE constraint failed')) {
      return 'A record with the same ID already exists.';
    }
    if (msg.contains('FOREIGN KEY constraint failed')) {
      return 'Referenced exercise does not exist.';
    }
    if (msg.contains('NOT NULL constraint failed')) {
      return 'A required field was missing.';
    }
    if (error.isDatabaseClosedError()) {
      return 'The database is closed.';
    }
    if (error.isReadOnlyError()) {
      return 'The database is opened in read-only mode.';
    }
    return error.toString();
  }

  void _validateExercise(Exercise exercise) {
    if (exercise.id.trim().isEmpty) {
      throw const DatabaseServiceException('Exercise ID cannot be empty.');
    }
    if (exercise.name.trim().isEmpty) {
      throw const DatabaseServiceException('Exercise name cannot be empty.');
    }
  }

  void _validatePrEntry(PrEntry entry) {
    if (entry.id.trim().isEmpty) {
      throw const DatabaseServiceException('PR entry ID cannot be empty.');
    }
    if (entry.exerciseId.trim().isEmpty) {
      throw const DatabaseServiceException(
        'PR entry must reference a valid exerciseId.',
      );
    }
    if (!entry.value.isFinite || entry.value <= 0) {
      throw const DatabaseServiceException(
        'PR entry value must be a finite number greater than zero.',
      );
    }
    if (entry.unit.trim().isEmpty) {
      throw const DatabaseServiceException('PR entry unit cannot be empty.');
    }
  }

  // ---------------------------------------------------------------------------
  // Exercises CRUD
  // ---------------------------------------------------------------------------

  /// Creates a new exercise row. Fails with [DatabaseServiceException] on
  /// invalid fields or duplicate ID.
  Future<Exercise> createExercise(Exercise exercise) async {
    _validateExercise(exercise);
    return _guard('create exercise "${exercise.name}"', () async {
      final db = await database;
      await db.insert(
        tableExercises,
        exercise.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      return exercise;
    });
  }

  /// Inserts or replaces an exercise row.
  Future<void> insertExercise(Exercise exercise) async {
    _validateExercise(exercise);
    await _guard('save exercise "${exercise.name}"', () async {
      final db = await database;
      await db.insert(
        tableExercises,
        exercise.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  /// Inserts or replaces multiple exercises atomically in a single transaction.
  Future<void> insertExercises(List<Exercise> exercises) async {
    if (exercises.isEmpty) return;
    for (final exercise in exercises) {
      _validateExercise(exercise);
    }
    await _guard('save ${exercises.length} exercises', () async {
      final db = await database;
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final exercise in exercises) {
          batch.insert(
            tableExercises,
            exercise.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });
    });
  }

  /// Reads all exercises ordered alphabetically (case-insensitive).
  Future<List<Exercise>> getAllExercises() async {
    return _guard('load exercises', () async {
      final db = await database;
      final rows = await db.query(
        tableExercises,
        orderBy: 'LOWER(name) ASC',
      );
      return rows.map(Exercise.fromMap).toList();
    });
  }

  /// Reads a single exercise by [id], returning `null` if not found.
  Future<Exercise?> getExerciseById(String id) async {
    if (id.trim().isEmpty) {
      throw const DatabaseServiceException('Exercise ID cannot be empty.');
    }
    return _guard('load exercise "$id"', () async {
      final db = await database;
      final rows = await db.query(
        tableExercises,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return Exercise.fromMap(rows.first);
    });
  }

  /// Updates an existing exercise and returns the number of affected rows.
  Future<int> updateExercise(Exercise exercise) async {
    _validateExercise(exercise);
    return _guard('update exercise "${exercise.name}"', () async {
      final db = await database;
      return db.update(
        tableExercises,
        exercise.toMap(),
        where: 'id = ?',
        whereArgs: [exercise.id],
      );
    });
  }

  /// Deletes an exercise and automatically cascades removal of its `pr_entries`.
  /// Returns the number of deleted exercise rows.
  Future<int> deleteExercise(String id) async {
    if (id.trim().isEmpty) {
      throw const DatabaseServiceException('Exercise ID cannot be empty.');
    }
    return _guard('delete exercise "$id"', () async {
      final db = await database;
      return db.delete(
        tableExercises,
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // PR Entries CRUD
  // ---------------------------------------------------------------------------

  /// Creates a new PR entry row. Fails with [DatabaseServiceException] on
  /// invalid fields, duplicate ID, or missing parent exercise.
  Future<PrEntry> createPrEntry(PrEntry entry) async {
    _validatePrEntry(entry);
    return _guard('create PR entry "${entry.id}"', () async {
      final db = await database;
      await db.insert(
        tablePrEntries,
        entry.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      return entry;
    });
  }

  /// Inserts or replaces a PR entry row.
  Future<void> insertPrEntry(PrEntry entry) async {
    _validatePrEntry(entry);
    await _guard('save PR entry "${entry.id}"', () async {
      final db = await database;
      await db.insert(
        tablePrEntries,
        entry.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  /// Inserts or replaces multiple PR entries atomically in a single transaction.
  Future<void> insertPrEntries(List<PrEntry> entries) async {
    if (entries.isEmpty) return;
    for (final entry in entries) {
      _validatePrEntry(entry);
    }
    await _guard('save ${entries.length} PR entries', () async {
      final db = await database;
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final entry in entries) {
          batch.insert(
            tablePrEntries,
            entry.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });
    });
  }

  /// Reads all PR entries sorted newest first.
  Future<List<PrEntry>> getAllPrEntries() async {
    return _guard('load PR entries', () async {
      final db = await database;
      final rows = await db.query(
        tablePrEntries,
        orderBy: 'dateAchieved DESC',
      );
      return rows.map(PrEntry.fromMap).toList();
    });
  }

  /// Reads all PR entries belonging to [exerciseId].
  Future<List<PrEntry>> getPrEntriesForExercise(
    String exerciseId, {
    bool newestFirst = true,
  }) async {
    if (exerciseId.trim().isEmpty) {
      throw const DatabaseServiceException('Exercise ID cannot be empty.');
    }
    return _guard('load PR entries for exercise "$exerciseId"', () async {
      final db = await database;
      final rows = await db.query(
        tablePrEntries,
        where: 'exerciseId = ?',
        whereArgs: [exerciseId],
        orderBy: newestFirst ? 'dateAchieved DESC' : 'dateAchieved ASC',
      );
      return rows.map(PrEntry.fromMap).toList();
    });
  }

  /// Reads a single PR entry by [id], returning `null` if not found.
  Future<PrEntry?> getPrEntryById(String id) async {
    if (id.trim().isEmpty) {
      throw const DatabaseServiceException('PR entry ID cannot be empty.');
    }
    return _guard('load PR entry "$id"', () async {
      final db = await database;
      final rows = await db.query(
        tablePrEntries,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return PrEntry.fromMap(rows.first);
    });
  }

  /// Updates an existing PR entry and returns the number of affected rows.
  Future<int> updatePrEntry(PrEntry entry) async {
    _validatePrEntry(entry);
    return _guard('update PR entry "${entry.id}"', () async {
      final db = await database;
      return db.update(
        tablePrEntries,
        entry.toMap(),
        where: 'id = ?',
        whereArgs: [entry.id],
      );
    });
  }

  /// Deletes a single PR entry and returns the number of deleted rows.
  Future<int> deletePrEntry(String id) async {
    if (id.trim().isEmpty) {
      throw const DatabaseServiceException('PR entry ID cannot be empty.');
    }
    return _guard('delete PR entry "$id"', () async {
      final db = await database;
      return db.delete(
        tablePrEntries,
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Removes all PR entries while preserving exercises.
  Future<int> clearAllPrEntries() async {
    return _guard('clear all PR entries', () async {
      final db = await database;
      return db.delete(tablePrEntries);
    });
  }

  /// Closes the open SQLite database handle if any.
  Future<void> close() async {
    await _guard('close database', () async {
      final existing = _database;
      if (existing != null && existing.isOpen) {
        await existing.close();
        _database = null;
      }
    });
  }
}
