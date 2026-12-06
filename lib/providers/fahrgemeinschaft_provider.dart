import 'package:material_ui/material_ui.dart';
import '../models/fahrgemeinschaft.dart';
import '../models/person.dart';
import '../models/user.dart';
import '../services/api_service.dart';

class FahrgemeinschaftProvider with ChangeNotifier {
  final ApiService _apiService;

  List<Fahrgemeinschaft> _fahrgemeinschaften = [];
  bool _isLoading = false;
  bool _isCalculatingRoutes = false;
  bool _isCalculatingAbrechnungen = false;
  final Set<String> _calculatingIds = {};
  final Set<String> _calculatingAbrechnungIds = {};
  String? _errorMessage;
  String _searchQuery = '';
  String _abrechnungsMonat = Fahrgemeinschaft.lastCompletedMonatJahr();

  FahrgemeinschaftProvider(this._apiService);

  List<Fahrgemeinschaft> get fahrgemeinschaften => _fahrgemeinschaften;
  bool get isLoading => _isLoading;
  bool get isCalculatingRoutes => _isCalculatingRoutes;
  bool get isCalculatingAbrechnungen => _isCalculatingAbrechnungen;
  bool isCalculatingFor(String id) => _calculatingIds.contains(id);
  bool isCalculatingAbrechnungFor(String id) =>
      _calculatingAbrechnungIds.contains(id);
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String get abrechnungsMonat => _abrechnungsMonat;

  void setAbrechnungsMonat(String monat) {
    final parsed = Fahrgemeinschaft.parseMonatJahr(monat);
    if (parsed != null) {
      _abrechnungsMonat =
          Fahrgemeinschaft.formatMonatJahr(parsed.monat, parsed.jahr);
    } else {
      _abrechnungsMonat = monat.trim();
    }
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  List<Fahrgemeinschaft> getFilteredFahrgemeinschaften(
      List<Person> allePersonen) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _fahrgemeinschaften;

    return _fahrgemeinschaften.where((fg) {
      if (fg.datumVonFormatted.toLowerCase().contains(query) ||
          fg.datumBisFormatted.toLowerCase().contains(query)) {
        return true;
      }
      final teilnehmer = fg.getTeilnehmer(allePersonen);
      for (final p in teilnehmer) {
        if (p.fullName.toLowerCase().contains(query) ||
            p.email.toLowerCase().contains(query) ||
            p.telefonnummer.toLowerCase().contains(query) ||
            p.adresse.toLowerCase().contains(query) ||
            p.kfzMarke.toLowerCase().contains(query) ||
            p.kfzTyp.toLowerCase().contains(query) ||
            p.kfzZusatz.toLowerCase().contains(query) ||
            p.kennzeichen.toLowerCase().contains(query)) {
          return true;
        }
      }
      return false;
    }).toList();
  }

  /// Ruft alle Fahrgemeinschaften ab und ermittelt automatisch für alle
  /// Fahrgemeinschaften die optimale Mitfahrer-Reihenfolge sowie Kilometer & Zeitdauer.
  Future<void> fetchFahrgemeinschaften(
    AppUser currentUser, {
    List<Person>? allePersonen,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await _apiService.getFahrgemeinschaften(
        currentUser.token,
        allePersonen: allePersonen,
      );
      _fahrgemeinschaften = list;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
    }
  }

  /// Ermittelt für eine einzelne Fahrgemeinschaft die zeitlichen Fahrstrecken
  /// (standardmäßig nur betroffene/fehlende Zeiträume, bei [forceRecalculateAll] alle).
  Future<Fahrgemeinschaft?> calculateRouteForFahrgemeinschaft({
    required AppUser? currentUser,
    required Fahrgemeinschaft fahrgemeinschaft,
    required List<Person> allePersonen,
    bool persist = true,
    bool forceRecalculateAll = false,
  }) async {
    final fgId = fahrgemeinschaft.id;
    if (fgId.isNotEmpty) {
      _calculatingIds.add(fgId);
      notifyListeners();
    }

    try {
      final optimized =
          await _apiService.calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: fahrgemeinschaft,
        allePersonen: allePersonen,
        token: currentUser?.token,
        persist: persist,
        forceRecalculateAll: forceRecalculateAll,
      );

      if (persist && fgId.isNotEmpty) {
        final idx = _fahrgemeinschaften.indexWhere((f) => f.id == fgId);
        if (idx != -1) {
          _fahrgemeinschaften[idx] = optimized;
        }
      }

      if (fgId.isNotEmpty) {
        _calculatingIds.remove(fgId);
      }
      notifyListeners();
      return optimized;
    } catch (e) {
      if (fgId.isNotEmpty) {
        _calculatingIds.remove(fgId);
      }
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
      return null;
    }
  }

  /// Ermittelt automatisch bzw. auf Knopfdruck für alle Fahrgemeinschaften
  /// die optimale Reihenfolge der Mitfahrer sowie Kilometer & Zeitdauer.
  Future<void> calculateRoutesForAllFahrgemeinschaften({
    required AppUser? currentUser,
    required List<Person> allePersonen,
    bool forceRecalculateAll = false,
  }) async {
    if (_fahrgemeinschaften.isEmpty || allePersonen.isEmpty) return;

    _isCalculatingRoutes = true;
    for (final fg in _fahrgemeinschaften) {
      if (fg.id.isNotEmpty) {
        _calculatingIds.add(fg.id);
      }
    }
    notifyListeners();

    try {
      final updatedList =
          await _apiService.calculateRoutesForAllFahrgemeinschaften(
        fahrgemeinschaften: _fahrgemeinschaften,
        allePersonen: allePersonen,
        token: currentUser?.token,
        persist: true,
        forceRecalculateAll: forceRecalculateAll,
      );
      _fahrgemeinschaften = updatedList;
      _calculatingIds.clear();
      _isCalculatingRoutes = false;
      notifyListeners();
    } catch (e) {
      _calculatingIds.clear();
      _isCalculatingRoutes = false;
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
    }
  }

  /// Aktualisiert nach einer Adressänderung einer Person selektiv nur die betroffenen
  /// Fahrgemeinschaften, betroffenen Fahrstreckenzeiträume und deren Monatsabrechnungen.
  Future<void> recalculateForChangedPerson({
    required AppUser? currentUser,
    required String personId,
    required List<Person> allePersonen,
  }) async {
    if (_fahrgemeinschaften.isEmpty ||
        allePersonen.isEmpty ||
        personId.trim().isEmpty) {
      return;
    }

    final affected = _fahrgemeinschaften
        .where((fg) => fg.istPersonBeteiligt(personId))
        .toList();
    if (affected.isEmpty) return;

    _isCalculatingRoutes = true;
    for (final fg in affected) {
      if (fg.id.isNotEmpty) _calculatingIds.add(fg.id);
    }
    notifyListeners();

    try {
      _fahrgemeinschaften =
          await _apiService.recalculateAffectedFahrgemeinschaftenForPerson(
        fahrgemeinschaften: _fahrgemeinschaften,
        personId: personId,
        allePersonen: allePersonen,
        token: currentUser?.token,
        persist: true,
      );
      _calculatingIds.clear();
      _isCalculatingRoutes = false;
      notifyListeners();
    } catch (e) {
      _calculatingIds.clear();
      _isCalculatingRoutes = false;
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
    }
  }

  /// Stellt sicher, dass für alle geladenen Fahrgemeinschaften die Routeninformationen
  /// (Reihenfolge, Kilometer und Zeitdauer) sowie die automatischen Monatsabrechnungen
  /// für alle vollständig in der Vergangenheit liegenden Monate berechnet wurden.
  Future<void> ensureRoutesCalculatedForAll({
    required AppUser? currentUser,
    required List<Person> allePersonen,
  }) async {
    if (_isCalculatingRoutes ||
        _fahrgemeinschaften.isEmpty ||
        allePersonen.isEmpty) {
      return;
    }
    final needsCalculation = _fahrgemeinschaften.any(
      (fg) => fg.mitfahrerIds.isNotEmpty && !fg.hatVollstaendigeRoutenInfos,
    );
    if (needsCalculation) {
      await calculateRoutesForAllFahrgemeinschaften(
        currentUser: currentUser,
        allePersonen: allePersonen,
      );
    }
    final needsCompletedAbrechnung = _fahrgemeinschaften.any((fg) {
      final completedMonths = fg.getAbgeschlosseneMonateImZeitraum();
      return completedMonths.any((m) => fg.getAbrechnungForMonat(m) == null);
    });
    if (needsCompletedAbrechnung && !_isCalculatingAbrechnungen) {
      _isCalculatingAbrechnungen = true;
      notifyListeners();
      try {
        _fahrgemeinschaften =
            await _apiService.ensureCompletedMonthsAbrechnungen(
          fahrgemeinschaften: _fahrgemeinschaften,
          allePersonen: allePersonen,
          token: currentUser?.token,
          persist: true,
        );
      } catch (e) {
        _errorMessage = _cleanErrorMessage(e);
      } finally {
        _isCalculatingAbrechnungen = false;
        notifyListeners();
      }
    }
  }

  /// Berechnet für eine einzelne Fahrgemeinschaft die Monatsabrechnung für den angegebenen
  /// Monat (Notation MM/JJJJ) und legt Gesamtkosten und Aufteilung auf die Mitfahrenden ab.
  Future<Fahrgemeinschaft?> calculateAbrechnungForFahrgemeinschaft({
    required AppUser? currentUser,
    required Fahrgemeinschaft fahrgemeinschaft,
    required List<Person> allePersonen,
    required String monat,
    bool persist = true,
    bool isManual = true,
  }) async {
    final parsed = Fahrgemeinschaft.parseMonatJahr(monat);
    if (parsed == null) {
      _errorMessage =
          'Bitte geben Sie den abzurechnenden Monat in der Notation MM/JJJJ ein (z. B. 10/2026).';
      notifyListeners();
      return null;
    }
    final normalizedMonat =
        Fahrgemeinschaft.formatMonatJahr(parsed.monat, parsed.jahr);

    final fgId = fahrgemeinschaft.id;
    if (fgId.isNotEmpty) {
      _calculatingAbrechnungIds.add(fgId);
      notifyListeners();
    }

    try {
      final updated = await _apiService.calculateAbrechnungForFahrgemeinschaft(
        fahrgemeinschaft: fahrgemeinschaft,
        allePersonen: allePersonen,
        monat: normalizedMonat,
        token: currentUser?.token,
        persist: persist,
        isManual: isManual,
      );

      if (persist && fgId.isNotEmpty) {
        final idx = _fahrgemeinschaften.indexWhere((f) => f.id == fgId);
        if (idx != -1) {
          _fahrgemeinschaften[idx] = updated;
        }
      }

      if (fgId.isNotEmpty) {
        _calculatingAbrechnungIds.remove(fgId);
      }
      _errorMessage = null;
      notifyListeners();
      return updated;
    } catch (e) {
      if (fgId.isNotEmpty) {
        _calculatingAbrechnungIds.remove(fgId);
      }
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
      return null;
    }
  }

  /// Berechnet automatisch bzw. auf Knopfdruck für alle Fahrgemeinschaften die Monatsabrechnung
  /// für den angegebenen Monat (Notation MM/JJJJ) und legt Gesamtkosten und Aufteilung ab.
  Future<bool> calculateAbrechnungForAllFahrgemeinschaften({
    required AppUser? currentUser,
    required List<Person> allePersonen,
    required String monat,
    bool isManual = true,
  }) async {
    final parsed = Fahrgemeinschaft.parseMonatJahr(monat);
    if (parsed == null) {
      _errorMessage =
          'Bitte geben Sie den abzurechnenden Monat in der Notation MM/JJJJ ein (z. B. 10/2026).';
      notifyListeners();
      return false;
    }
    final normalizedMonat =
        Fahrgemeinschaft.formatMonatJahr(parsed.monat, parsed.jahr);
    _abrechnungsMonat = normalizedMonat;

    if (_fahrgemeinschaften.isEmpty || allePersonen.isEmpty) {
      notifyListeners();
      return true;
    }

    _isCalculatingAbrechnungen = true;
    for (final fg in _fahrgemeinschaften) {
      if (fg.id.isNotEmpty) {
        _calculatingAbrechnungIds.add(fg.id);
      }
    }
    notifyListeners();

    try {
      final updatedList =
          await _apiService.calculateAbrechnungForAllFahrgemeinschaften(
        fahrgemeinschaften: _fahrgemeinschaften,
        allePersonen: allePersonen,
        monat: normalizedMonat,
        token: currentUser?.token,
        persist: true,
        isManual: isManual,
      );
      _fahrgemeinschaften = updatedList;
      _calculatingAbrechnungIds.clear();
      _isCalculatingAbrechnungen = false;
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      _calculatingAbrechnungIds.clear();
      _isCalculatingAbrechnungen = false;
      _errorMessage = _cleanErrorMessage(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> createFahrgemeinschaft({
    required AppUser currentUser,
    required String datumVon,
    required String datumBis,
    required String fahrerId,
    required List<String> teilnehmerIds,
    List<FahrgemeinschaftTeilnehmer>? teilnehmerListe,
    List<Person>? allePersonen,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _apiService.createFahrgemeinschaft(
        token: currentUser.token,
        currentUser: currentUser,
        datumVon: datumVon,
        datumBis: datumBis,
        fahrerId: fahrerId,
        teilnehmerIds: teilnehmerIds,
        teilnehmerListe: teilnehmerListe,
        allePersonen: allePersonen,
      );
      _fahrgemeinschaften.insert(0, created);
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

  Future<bool> updateFahrgemeinschaft({
    required AppUser currentUser,
    required String id,
    required String datumVon,
    required String datumBis,
    required String fahrerId,
    required List<String> teilnehmerIds,
    List<FahrgemeinschaftTeilnehmer>? teilnehmerListe,
    List<FahrstreckeZeitraum>? existingFahrstrecken,
    List<Person>? allePersonen,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _apiService.updateFahrgemeinschaft(
        token: currentUser.token,
        currentUser: currentUser,
        id: id,
        datumVon: datumVon,
        datumBis: datumBis,
        fahrerId: fahrerId,
        teilnehmerIds: teilnehmerIds,
        teilnehmerListe: teilnehmerListe,
        existingFahrstrecken: existingFahrstrecken,
        allePersonen: allePersonen,
      );
      final idx = _fahrgemeinschaften.indexWhere((f) => f.id == id);
      if (idx != -1) {
        _fahrgemeinschaften[idx] = updated;
      } else {
        _fahrgemeinschaften.insert(0, updated);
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

  Future<bool> deleteFahrgemeinschaft({
    required AppUser currentUser,
    required String id,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _apiService.deleteFahrgemeinschaft(
        token: currentUser.token,
        id: id,
      );
      _fahrgemeinschaften.removeWhere((f) => f.id == id);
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
