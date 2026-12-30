import 'package:material_ui/material_ui.dart';

import '../services/storage_service.dart';

/// Holds user preferences (theme mode and default weight unit).
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._storage);

  final StorageService _storage;

  ThemeMode _themeMode = ThemeMode.system;
  String _preferredWeightUnit = 'kg';
  bool _isLoaded = false;

  ThemeMode get themeMode => _themeMode;
  String get preferredWeightUnit => _preferredWeightUnit;
  bool get isLoaded => _isLoaded;

  Future<void> load() async {
    _themeMode = await _storage.loadThemeMode();
    _preferredWeightUnit = await _storage.loadPreferredWeightUnit();
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    final previousMode = _themeMode;
    _themeMode = mode;
    notifyListeners();
    try {
      await _storage.saveThemeMode(mode);
    } catch (_) {
      _themeMode = previousMode;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setPreferredWeightUnit(String unit) async {
    final normalized = unit == 'lb' ? 'lb' : 'kg';
    if (_preferredWeightUnit == normalized) return;
    final previousUnit = _preferredWeightUnit;
    _preferredWeightUnit = normalized;
    notifyListeners();
    try {
      await _storage.savePreferredWeightUnit(normalized);
    } catch (_) {
      _preferredWeightUnit = previousUnit;
      notifyListeners();
      rethrow;
    }
  }
}
