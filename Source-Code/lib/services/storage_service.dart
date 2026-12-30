import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../utils/constants.dart';

/// Persistence contract for PR Book local storage.
abstract class StorageService {
  Future<bool> hasInitialized();
  Future<void> setInitialized(bool value);

  Future<List<Exercise>> loadExercises();
  Future<void> saveExercises(List<Exercise> exercises);

  Future<List<PersonalRecord>> loadRecords();
  Future<void> saveRecords(List<PersonalRecord> records);

  Future<ThemeMode> loadThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);

  Future<String> loadPreferredWeightUnit();
  Future<void> savePreferredWeightUnit(String unit);
}

/// Offline-first [StorageService] backed by [SharedPreferences] JSON strings.
class SharedPrefsStorageService implements StorageService {
  SharedPrefsStorageService(this._prefs);

  final SharedPreferences _prefs;

  static Future<SharedPrefsStorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return SharedPrefsStorageService(prefs);
  }

  @override
  Future<bool> hasInitialized() async {
    return _prefs.getBool(AppConstants.keyHasInitialized) ?? false;
  }

  @override
  Future<void> setInitialized(bool value) async {
    await _requireWriteSuccess(
      _prefs.setBool(AppConstants.keyHasInitialized, value),
      'initialization state',
    );
  }

  @override
  Future<List<Exercise>> loadExercises() async {
    final raw = _prefs.getString(AppConstants.keyExercises);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((item) => Exercise.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveExercises(List<Exercise> exercises) async {
    final encoded = jsonEncode(exercises.map((e) => e.toJson()).toList());
    await _requireWriteSuccess(
      _prefs.setString(AppConstants.keyExercises, encoded),
      'exercises',
    );
  }

  @override
  Future<List<PersonalRecord>> loadRecords() async {
    final raw = _prefs.getString(AppConstants.keyRecords);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((item) => PersonalRecord.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveRecords(List<PersonalRecord> records) async {
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await _requireWriteSuccess(
      _prefs.setString(AppConstants.keyRecords, encoded),
      'personal records',
    );
  }

  @override
  Future<ThemeMode> loadThemeMode() async {
    final raw = _prefs.getString(AppConstants.keyThemeMode);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    await _requireWriteSuccess(
      _prefs.setString(AppConstants.keyThemeMode, mode.name),
      'theme preference',
    );
  }

  @override
  Future<String> loadPreferredWeightUnit() async {
    final raw = _prefs.getString(AppConstants.keyWeightUnit);
    if (raw == 'lb') return 'lb';
    return 'kg';
  }

  @override
  Future<void> savePreferredWeightUnit(String unit) async {
    final normalized = unit == 'lb' ? 'lb' : 'kg';
    await _requireWriteSuccess(
      _prefs.setString(AppConstants.keyWeightUnit, normalized),
      'weight unit preference',
    );
  }

  Future<void> _requireWriteSuccess(
    Future<bool> write,
    String setting,
  ) async {
    if (!await write) {
      throw StateError('Failed to persist $setting.');
    }
  }
}
