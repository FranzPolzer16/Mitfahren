import 'package:material_ui/material_ui.dart';
import '../models/person.dart';
import '../models/user.dart';
import '../services/api_service.dart';

class PersonProvider with ChangeNotifier {
  final ApiService _apiService;

  List<Person> _persons = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _searchQuery = '';

  PersonProvider(this._apiService);

  List<Person> get persons => _persons;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Gibt den eigenen Personendatensatz des aktuellen Benutzers zurück
  Person? getMyPerson(AppUser currentUser) {
    final email = currentUser.email.trim().toLowerCase();
    final id = currentUser.id;
    for (final p in _persons) {
      if (p.userEmail.trim().toLowerCase() == email || p.userId == id) {
        return p;
      }
    }
    return null;
  }

  /// Prüft, ob der angemeldete Benutzer bereits einen Personendatensatz hat
  bool hasMyPerson(AppUser currentUser) {
    return getMyPerson(currentUser) != null;
  }

  /// Gibt die gefilterten Personen zurück (inklusive Sortierung: Eigener Datensatz oben)
  List<Person> getFilteredPersons(AppUser? currentUser) {
    final query = _searchQuery.trim().toLowerCase();
    List<Person> list = _persons;

    if (query.isNotEmpty) {
      list = list.where((p) {
        return p.fullName.toLowerCase().contains(query) ||
            p.email.toLowerCase().contains(query) ||
            p.telefonnummer.toLowerCase().contains(query) ||
            p.adresse.toLowerCase().contains(query) ||
            p.arbeitsplatzAdresse.toLowerCase().contains(query) ||
            p.geschlecht.toLowerCase().contains(query) ||
            p.fahrzeugtyp.toLowerCase().contains(query) ||
            p.kennzeichen.toLowerCase().contains(query) ||
            p.rollenText.toLowerCase().contains(query);
      }).toList();
    }

    if (currentUser == null) return list;

    // Eigener Datensatz an die erste Position
    final userEmail = currentUser.email.toLowerCase();
    final sorted = List<Person>.from(list);
    sorted.sort((a, b) {
      final aIsMe =
          a.userEmail.toLowerCase() == userEmail || a.userId == currentUser.id;
      final bIsMe =
          b.userEmail.toLowerCase() == userEmail || b.userId == currentUser.id;
      if (aIsMe && !bIsMe) return -1;
      if (!aIsMe && bIsMe) return 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return sorted;
  }

  /// Ruft alle Personendatensätze vom Server ab
  Future<void> fetchPersons(AppUser currentUser) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await _apiService.getPersons(currentUser.token);
      _persons = list;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
    }
  }

  /// Ermittelt mit Hilfe von Google Maps die Entfernung zwischen Wohnort und Arbeitsplatz für das Auto (in km)
  Future<double> calculateDrivingDistanceKm({
    required AppUser? currentUser,
    required String wohnortAdresse,
    required String arbeitsplatzAdresse,
  }) async {
    return _apiService.calculateDrivingDistanceKm(
      wohnortAdresse: wohnortAdresse,
      arbeitsplatzAdresse: arbeitsplatzAdresse,
      token: currentUser?.token,
    );
  }

  /// Führt beim ersten Aufruf nach dem Neustart des Dialogs für jede Person,
  /// bei der noch kein Wert im Feld 'Entfernung zum Arbeitsplatz' enthalten ist,
  /// die Google-Maps-Entfernungsberechnung für das Auto aus.
  Future<void> ensureMissingDistancesOnDialogStart(AppUser currentUser) async {
    if (_persons.isEmpty) {
      await fetchPersons(currentUser);
      return;
    }

    bool anyUpdated = false;
    for (int i = 0; i < _persons.length; i++) {
      final p = _persons[i];
      if (p.entfernungWohnortArbeitsplatz <= 0 &&
          p.adresse.trim().isNotEmpty &&
          p.arbeitsplatzAdresse.trim().isNotEmpty) {
        final km = await _apiService.calculateDrivingDistanceKm(
          wohnortAdresse: p.adresse,
          arbeitsplatzAdresse: p.arbeitsplatzAdresse,
          token: currentUser.token,
        );
        if (km > 0) {
          _persons[i] = p.copyWith(entfernungWohnortArbeitsplatz: km);
          anyUpdated = true;
        }
      }
    }
    if (anyUpdated) {
      notifyListeners();
    }
  }

  /// Legt den Personendatensatz für den angemeldeten Benutzer an
  Future<bool> createMyPerson({
    required AppUser currentUser,
    required String name,
    required String vorname,
    String geschlecht = '',
    required String email,
    required String telefonnummer,
    required String adresse,
    String arbeitsplatzAdresse = '',
    double entfernungWohnortArbeitsplatz = 0.0,
    List<PersonAdresseZeitraum>? adressen,
    String? adresseGueltigAb,
    String kfzMarke = '',
    String kfzTyp = '',
    String kfzZusatz = '',
    String kfzBaujahr = '',
    String kennzeichen = '',
    int anzahlMitfahrer = 0,
    double kostenProKm = 0.0,
    bool istFahrer = false,
    bool istMitfahrer = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newPerson = await _apiService.createPerson(
        token: currentUser.token,
        currentUser: currentUser,
        name: name,
        vorname: vorname,
        geschlecht: geschlecht,
        email: email,
        telefonnummer: telefonnummer,
        adresse: adresse,
        arbeitsplatzAdresse: arbeitsplatzAdresse,
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        adressen: adressen,
        adresseGueltigAb: adresseGueltigAb,
        kfzMarke: kfzMarke,
        kfzTyp: kfzTyp,
        kfzZusatz: kfzZusatz,
        kfzBaujahr: kfzBaujahr,
        kennzeichen: kennzeichen,
        anzahlMitfahrer: anzahlMitfahrer,
        kostenProKm: kostenProKm,
        istFahrer: istFahrer,
        istMitfahrer: istMitfahrer,
      );

      _persons.insert(0, newPerson);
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

  /// Ändert den Personendatensatz des angemeldeten Benutzers
  /// Backend sichert ab, dass nur der Eigentümer ändern kann
  Future<bool> updateMyPerson({
    required AppUser currentUser,
    required String id,
    required String name,
    required String vorname,
    String geschlecht = '',
    required String email,
    required String telefonnummer,
    required String adresse,
    String arbeitsplatzAdresse = '',
    double entfernungWohnortArbeitsplatz = 0.0,
    List<PersonAdresseZeitraum>? adressen,
    String? adresseGueltigAb,
    String kfzMarke = '',
    String kfzTyp = '',
    String kfzZusatz = '',
    String kfzBaujahr = '',
    String kennzeichen = '',
    int anzahlMitfahrer = 0,
    double kostenProKm = 0.0,
    bool istFahrer = false,
    bool istMitfahrer = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final existingIndex = _persons.indexWhere((p) => p.id == id);
      final existing = existingIndex != -1 ? _persons[existingIndex] : null;
      final addressChanged = existing != null &&
          (existing.adresse.trim().toLowerCase() !=
                  adresse.trim().toLowerCase() ||
              existing.arbeitsplatzAdresse.trim().toLowerCase() !=
                  arbeitsplatzAdresse.trim().toLowerCase() ||
              (adressen != null &&
                  adressen.length != existing.adressen.length));

      final updated = await _apiService.updatePerson(
        token: currentUser.token,
        currentUser: currentUser,
        id: id,
        name: name,
        vorname: vorname,
        geschlecht: geschlecht,
        email: email,
        telefonnummer: telefonnummer,
        adresse: adresse,
        arbeitsplatzAdresse: arbeitsplatzAdresse,
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        adressen: adressen,
        adresseGueltigAb: adresseGueltigAb,
        kfzMarke: kfzMarke,
        kfzTyp: kfzTyp,
        kfzZusatz: kfzZusatz,
        kfzBaujahr: kfzBaujahr,
        kennzeichen: kennzeichen,
        anzahlMitfahrer: anzahlMitfahrer,
        kostenProKm: kostenProKm,
        istFahrer: istFahrer,
        istMitfahrer: istMitfahrer,
        addressChanged: addressChanged,
      );

      final index = _persons.indexWhere((p) => p.id == id);
      if (index != -1) {
        _persons[index] = updated;
      }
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

  String _cleanErrorMessage(dynamic e) {
    var str = e.toString();
    if (str.startsWith('Exception: ')) {
      str = str.substring(11);
    }
    return str;
  }
}
