import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/fahrgemeinschaft.dart';
import '../models/person.dart';
import '../models/user.dart';

class StorageService {
  static const String _keyGasUrl = 'gas_web_app_url';
  static const String _keyDemoMode = 'is_demo_mode';
  static const String _keyCurrentUser = 'current_app_user';
  static const String _keyPersonExtras = 'person_extra_fields';
  static const String _keyFahrgemeinschaften = 'local_fahrgemeinschaften';
  static const String _keyCleanedFutureAbrechnungenV1 = 'cleaned_future_abrechnungen_v1';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  // --- GAS URL ---
  String? getGasUrl() {
    return _prefs.getString(_keyGasUrl);
  }

  Future<void> setGasUrl(String url) async {
    await _prefs.setString(_keyGasUrl, url.trim());
  }

  // --- Demo Mode ---
  // Defaults to true if no URL is configured yet
  bool isDemoMode() {
    final hasUrl = getGasUrl() != null && getGasUrl()!.isNotEmpty;
    return _prefs.getBool(_keyDemoMode) ?? !hasUrl;
  }

  Future<void> setDemoMode(bool enabled) async {
    await _prefs.setBool(_keyDemoMode, enabled);
  }

  // --- Current User ---
  AppUser? getCurrentUser() {
    final userJsonStr = _prefs.getString(_keyCurrentUser);
    if (userJsonStr == null || userJsonStr.isEmpty) return null;
    try {
      final map = jsonDecode(userJsonStr) as Map<String, dynamic>;
      return AppUser.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCurrentUser(AppUser user) async {
    final jsonStr = jsonEncode(user.toJson());
    await _prefs.setString(_keyCurrentUser, jsonStr);
  }

  Future<void> clearCurrentUser() async {
    await _prefs.remove(_keyCurrentUser);
  }

  // --- Lokaler Fallback-Speicher für Zusatzfelder (z.B. arbeitsplatzAdresse, geschlecht, Kfz, Rollen) ---
  Map<String, dynamic> _getAllPersonExtras() {
    final raw = _prefs.getString(_keyPersonExtras);
    if (raw == null || raw.isEmpty) return {};
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  Future<void> savePersonExtras({
    required String personId,
    required String userEmail,
    required String arbeitsplatzAdresse,
    required String geschlecht,
    double entfernungWohnortArbeitsplatz = 0.0,
    List<PersonAdresseZeitraum> adressen = const [],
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
    final all = _getAllPersonExtras();
    final data = {
      'geschlecht': geschlecht,
      'arbeitsplatzAdresse': arbeitsplatzAdresse,
      'entfernungWohnortArbeitsplatz': entfernungWohnortArbeitsplatz,
      'adressen': adressen.map((a) => a.toJson()).toList(),
      'kfzMarke': kfzMarke,
      'kfzTyp': kfzTyp,
      'kfzZusatz': kfzZusatz,
      'kfzBaujahr': kfzBaujahr,
      'kennzeichen': kennzeichen,
      'anzahlMitfahrer': anzahlMitfahrer,
      'kostenProKm': kostenProKm,
      'istFahrer': istFahrer,
      'istMitfahrer': istMitfahrer,
    };
    if (personId.isNotEmpty) {
      all['id:$personId'] = data;
    }
    if (userEmail.isNotEmpty) {
      all['email:${userEmail.trim().toLowerCase()}'] = data;
    }
    await _prefs.setString(_keyPersonExtras, jsonEncode(all));
  }

  Map<String, dynamic>? getPersonExtras({
    required String personId,
    required String userEmail,
  }) {
    final all = _getAllPersonExtras();
    final byId = personId.isNotEmpty ? all['id:$personId'] : null;
    final byEmail = userEmail.isNotEmpty
        ? all['email:${userEmail.trim().toLowerCase()}']
        : null;
    final found = (byId ?? byEmail) as Map<String, dynamic>?;
    if (found == null) return null;
    final rawAdressen = found['adressen'];
    final parsedAdressen = <PersonAdresseZeitraum>[];
    if (rawAdressen is List) {
      for (final item in rawAdressen) {
        if (item is Map) {
          parsedAdressen.add(
            PersonAdresseZeitraum.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return {
      'geschlecht': found['geschlecht']?.toString() ?? '',
      'arbeitsplatzAdresse': found['arbeitsplatzAdresse']?.toString() ?? '',
      'entfernungWohnortArbeitsplatz': found['entfernungWohnortArbeitsplatz'] is num
          ? (found['entfernungWohnortArbeitsplatz'] as num).toDouble()
          : double.tryParse(
                  found['entfernungWohnortArbeitsplatz']?.toString().replaceAll(',', '.') ?? '0') ??
              0.0,
      'adressen': parsedAdressen,
      'kfzMarke': found['kfzMarke']?.toString() ?? '',
      'kfzTyp': found['kfzTyp']?.toString() ?? found['fahrzeugtyp']?.toString() ?? '',
      'kfzZusatz': found['kfzZusatz']?.toString() ?? '',
      'kfzBaujahr': found['kfzBaujahr']?.toString() ?? '',
      'kennzeichen': found['kennzeichen']?.toString() ?? '',
      'anzahlMitfahrer': found['anzahlMitfahrer'] is int
          ? found['anzahlMitfahrer']
          : int.tryParse(found['anzahlMitfahrer']?.toString() ?? '0') ?? 0,
      'kostenProKm': found['kostenProKm'] is num
          ? (found['kostenProKm'] as num).toDouble()
          : double.tryParse(found['kostenProKm']?.toString().replaceAll(',', '.') ?? '0') ?? 0.0,
      'istFahrer': found['istFahrer'] == true ||
          found['istFahrer']?.toString().toLowerCase() == 'true',
      'istMitfahrer': found['istMitfahrer'] == true ||
          found['istMitfahrer']?.toString().toLowerCase() == 'true',
    };
  }

  // --- Lokaler Speicher / Fallback für Fahrgemeinschaften ---
  List<Fahrgemeinschaft> getLocalFahrgemeinschaften() {
    final raw = _prefs.getString(_keyFahrgemeinschaften);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => Fahrgemeinschaft.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveLocalFahrgemeinschaften(List<Fahrgemeinschaft> list) async {
    final encoded = jsonEncode(list.map((fg) => fg.toJson()).toList());
    await _prefs.setString(_keyFahrgemeinschaften, encoded);
  }

  // --- Einmalige Bereinigung zukünftiger/laufender Monatsabrechnungen ---
  bool hasCleanedFutureAbrechnungen() {
    return _prefs.getBool(_keyCleanedFutureAbrechnungenV1) ?? false;
  }

  Future<void> setCleanedFutureAbrechnungen(bool value) async {
    await _prefs.setBool(_keyCleanedFutureAbrechnungenV1, value);
  }
}
