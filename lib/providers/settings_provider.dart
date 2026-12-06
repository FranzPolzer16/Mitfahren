import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

class SettingsProvider with ChangeNotifier {
  final StorageService _storageService;
  final ApiService _apiService;

  late String _gasUrl;
  late bool _isDemoMode;
  bool _isTesting = false;
  String? _testResult;
  bool _isSuccess = false;

  SettingsProvider(this._storageService, this._apiService) {
    _gasUrl = _storageService.getGasUrl() ?? '';
    _isDemoMode = _storageService.isDemoMode();
  }

  String get gasUrl => _gasUrl;
  bool get isDemoMode => _isDemoMode;
  bool get isTesting => _isTesting;
  String? get testResult => _testResult;
  bool get isSuccess => _isSuccess;

  Future<void> setGasUrl(String url) async {
    _gasUrl = url.trim();
    await _storageService.setGasUrl(_gasUrl);
    // Wenn eine URL gesetzt wird und Demo-Modus an ist, schalten wir auf Live um
    if (_gasUrl.isNotEmpty && _isDemoMode) {
      await setDemoMode(false);
    }
    notifyListeners();
  }

  Future<void> setDemoMode(bool enabled) async {
    _isDemoMode = enabled;
    await _storageService.setDemoMode(enabled);
    notifyListeners();
  }

  Future<bool> testConnection([String? customUrl]) async {
    final targetUrl = customUrl ?? _gasUrl;
    if (targetUrl.isEmpty) {
      _testResult = 'Bitte geben Sie zuerst eine Google Apps Script URL ein.';
      _isSuccess = false;
      notifyListeners();
      return false;
    }

    _isTesting = true;
    _testResult = null;
    notifyListeners();

    try {
      final success = await _apiService.testConnection(targetUrl);
      _isTesting = false;
      _isSuccess = success;
      if (success) {
        _testResult =
            'Verbindung erfolgreich! Google Apps Script Backend antwortet.';
      } else {
        _testResult =
            'Verbindung fehlgeschlagen. Bitte prüfen Sie URL und Berechtigungen ("Jeder").';
      }
      notifyListeners();
      return success;
    } catch (e) {
      _isTesting = false;
      _isSuccess = false;
      _testResult = 'Fehler beim Verbindungsaufbau: $e';
      notifyListeners();
      return false;
    }
  }

  void clearTestResult() {
    _testResult = null;
    notifyListeners();
  }
}
