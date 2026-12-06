import 'package:material_ui/material_ui.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

class AuthProvider with ChangeNotifier {
  final ApiService _apiService;
  final StorageService _storageService;

  AppUser? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  AuthProvider(this._apiService, this._storageService) {
    _currentUser = _storageService.getCurrentUser();
  }

  AppUser? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _apiService.login(email: email, password: password);
      _currentUser = user;
      await _storageService.saveCurrentUser(user);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> register(String email, String password, String username) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _apiService.register(
        email: email,
        password: password,
        username: username,
      );
      _currentUser = user;
      await _storageService.saveCurrentUser(user);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    final token = _currentUser?.token;
    _currentUser = null;
    await _storageService.clearCurrentUser();
    notifyListeners();

    if (token != null) {
      await _apiService.logout(token);
    }
  }

  String _cleanErrorMessage(dynamic e) {
    var str = e.toString();
    if (str.startsWith('Exception: ')) {
      str = str.substring(11);
    }
    return str;
  }
}
