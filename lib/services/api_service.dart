import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../models/fahrgemeinschaft.dart';
import '../models/user.dart';
import '../models/person.dart';
import 'storage_service.dart';

class ApiService {
  final StorageService _storageService;

  ApiService(this._storageService);

  // In-Memory Demo Datenbank für den Demo-Modus
  static final List<Map<String, dynamic>> _demoUsers = [
    {
      'id': 'user_demo_1',
      'email': 'max@muster.de',
      'password': 'password123',
      'username': 'MaxMuster',
    },
    {
      'id': 'user_demo_2',
      'email': 'anna@schmidt.de',
      'password': 'password123',
      'username': 'AnnaSchmidt',
    },
  ];

  static final List<Person> _demoPersons = [
    Person(
      id: 'person_demo_1',
      userId: 'user_demo_1',
      userEmail: 'max@muster.de',
      name: 'Mustermann',
      vorname: 'Max',
      geschlecht: 'männlich',
      email: 'max@muster.de',
      telefonnummer: '+49 170 1234567',
      adresse: 'Musterstraße 12, 10115 Berlin',
      arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
      entfernungWohnortArbeitsplatz: 12.5,
      kfzMarke: 'VW',
      kfzTyp: 'Passat',
      kfzZusatz: 'Variant Kombi 2.0 TDI',
      kfzBaujahr: '2022',
      kennzeichen: 'B-MM 2026',
      anzahlMitfahrer: 3,
      kostenProKm: 0.30,
      istFahrer: true,
      istMitfahrer: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
    ),
    Person(
      id: 'person_demo_2',
      userId: 'user_demo_2',
      userEmail: 'anna@schmidt.de',
      name: 'Schmidt',
      vorname: 'Anna',
      geschlecht: 'weiblich',
      email: 'anna@schmidt.de',
      telefonnummer: '+49 171 9876543',
      adresse: 'Goethestraße 5, 80336 München',
      arbeitsplatzAdresse: 'Willy-Brandt-Platz 2, 81829 München',
      entfernungWohnortArbeitsplatz: 18.0,
      kfzMarke: 'BMW',
      kfzTyp: '3er',
      kfzZusatz: 'Touring',
      kfzBaujahr: '2021',
      kennzeichen: 'M-AS 404',
      anzahlMitfahrer: 2,
      kostenProKm: 0.25,
      istFahrer: true,
      istMitfahrer: false,
      updatedAt: DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
    ),
    Person(
      id: 'person_demo_3',
      userId: 'user_external_3',
      userEmail: 'lisa.becker@beispiel.de',
      name: 'Becker',
      vorname: 'Lisa',
      geschlecht: 'weiblich',
      email: 'lisa.becker@beispiel.de',
      telefonnummer: '+49 152 5554321',
      adresse: 'Hauptstraße 88, 50667 Köln',
      arbeitsplatzAdresse: 'Ottoplatz 1, 50679 Köln',
      entfernungWohnortArbeitsplatz: 8.5,
      kfzMarke: '',
      kfzTyp: '',
      kfzZusatz: '',
      kfzBaujahr: '',
      kennzeichen: '',
      anzahlMitfahrer: 0,
      kostenProKm: 0.0,
      istFahrer: false,
      istMitfahrer: true,
      updatedAt: DateTime.now().toIso8601String(),
    ),
  ];

  static final List<Fahrgemeinschaft> _demoFahrgemeinschaften = [
    Fahrgemeinschaft(
      id: 'fg_demo_1',
      createdByUserId: 'user_demo_1',
      createdByUserEmail: 'max@muster.de',
      datumVon: '01.10.2026',
      datumBis: '30.11.2026',
      fahrerId: 'person_demo_1',
      teilnehmerIds: ['person_demo_1', 'person_demo_2', 'person_demo_3'],
      updatedAt: DateTime.now().subtract(const Duration(hours: 6)).toIso8601String(),
    ),
  ];

  /// Sendet eine POST-Anfrage und folgt dabei 301/302/303-Weiterleitungen per GET
  /// (sowie 307/308 per POST). Auf Android/iOS/Desktop folgt dart:io bei HTTP POST
  /// standardmäßig keinen 302-Redirects – Google Apps Script liefert das JSON-Ergebnis
  /// von doPost(e) jedoch immer hinter einem 302-Redirect (script.googleusercontent.com) aus.
  Future<http.Response> _postWithRedirects(
    Uri uri,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final encodedBody = jsonEncode(payload);
    const postHeaders = <String, String>{
      'Content-Type': 'text/plain;charset=utf-8',
      'Accept': 'application/json',
    };

    Uri currentUri = uri;
    http.Response response = await http
        .post(currentUri, headers: postHeaders, body: encodedBody)
        .timeout(timeout);

    int redirectCount = 0;
    while ((response.statusCode == 301 ||
            response.statusCode == 302 ||
            response.statusCode == 303 ||
            response.statusCode == 307 ||
            response.statusCode == 308) &&
        redirectCount < 5) {
      final location = response.headers['location'];
      if (location == null || location.isEmpty) {
        break;
      }
      currentUri = currentUri.resolve(location);
      if (response.statusCode == 307 || response.statusCode == 308) {
        response = await http
            .post(currentUri, headers: postHeaders, body: encodedBody)
            .timeout(timeout);
      } else {
        response = await http
            .get(currentUri, headers: const {'Accept': 'application/json'})
            .timeout(timeout);
      }
      redirectCount++;
    }

    return response;
  }

  /// Testet die Verbindung zu einer Google Apps Script URL
  Future<bool> testConnection(String url) async {
    try {
      final cleanUrl = url.trim();
      final uri = Uri.parse(cleanUrl).replace(queryParameters: {'action': 'ping'});
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        return data['success'] == true;
      }
      return false;
    } catch (_) {
      // Alternativ per POST (inkl. Redirect-Auflösung) testen
      try {
        final response = await _postWithRedirects(
          Uri.parse(url.trim()),
          {'action': 'ping'},
          timeout: const Duration(seconds: 10),
        );
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          return data['success'] == true;
        }
      } catch (_) {}
      return false;
    }
  }

  /// Sendet eine POST-Anfrage an das Google Apps Script Backend
  Future<Map<String, dynamic>> _sendPost(Map<String, dynamic> payload) async {
    final url = _storageService.getGasUrl();
    if (url == null || url.isEmpty) {
      throw Exception('Keine Google Apps Script URL hinterlegt. Bitte in den Einstellungen konfigurieren.');
    }

    String responseText = '';
    try {
      // text/plain verhindert Preflight-CORS-Blockaden in Flutter Web bei Google Apps Script;
      // _postWithRedirects löst den 302-Redirect von Google Apps Script auf Android/iOS/Desktop auf.
      final response = await _postWithRedirects(
        Uri.parse(url.trim()),
        payload,
      );

      responseText = utf8.decode(response.bodyBytes);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(responseText) as Map<String, dynamic>;
        if (decoded['success'] != true) {
          throw Exception(decoded['error'] ?? 'Unbekannter Serverfehler.');
        }
        return decoded;
      } else {
        throw Exception('Server antwortete mit Statuscode: ${response.statusCode}');
      }
    } catch (e) {
      if (e is FormatException) {
        if (responseText.contains('accounts.google.com') ||
            responseText.contains('ServiceLogin')) {
          throw Exception(
            'Google verlangt eine Google-Anmeldung. Bitte stellen Sie die Web-App in Google Apps Script auf Zugriff: "Jeder" (nicht "Jeder mit einem Google-Konto") und verwenden Sie die /exec-URL.',
          );
        }
        throw Exception(
          'Antwort vom Server konnte nicht als JSON verarbeitet werden. Bitte prüfen Sie die /exec-URL und Berechtigung (Zugriff: "Jeder").',
        );
      }
      rethrow;
    }
  }

  // ============================================================================
  // AUTHENTIFIZIERUNG
  // ============================================================================

  /// Benutzer registrieren
  Future<AppUser> register({
    required String email,
    required String password,
    required String username,
  }) async {
    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 600)); // Ladezeit simulieren
      final cleanEmail = email.trim().toLowerCase();
      final exists = _demoUsers.any((u) => (u['email'] as String).toLowerCase() == cleanEmail);
      if (exists) {
        throw Exception('Ein Benutzer mit dieser E-Mail-Adresse existiert bereits.');
      }
      final newId = 'user_demo_${DateTime.now().millisecondsSinceEpoch}';
      final newUserMap = {
        'id': newId,
        'email': cleanEmail,
        'password': password,
        'username': username.trim(),
      };
      _demoUsers.add(newUserMap);
      return AppUser(
        id: newId,
        email: cleanEmail,
        username: username.trim(),
        token: 'demo_token_$newId',
      );
    }

    final res = await _sendPost({
      'action': 'register',
      'email': email,
      'password': password,
      'username': username,
    });

    final userData = res['user'] as Map<String, dynamic>;
    final token = res['token']?.toString();
    return AppUser.fromJson(userData, token: token);
  }

  /// Benutzer anmelden
  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 500));
      final cleanEmail = email.trim().toLowerCase();
      final user = _demoUsers.firstWhere(
        (u) => (u['email'] as String).toLowerCase() == cleanEmail,
        orElse: () => {},
      );

      if (user.isEmpty) {
        throw Exception('Kein Benutzer mit dieser E-Mail-Adresse gefunden.');
      }

      if (user['password'] != password) {
        throw Exception('Ungültiges Passwort.');
      }

      return AppUser(
        id: user['id'],
        email: user['email'],
        username: user['username'],
        token: 'demo_token_${user['id']}',
      );
    }

    final res = await _sendPost({
      'action': 'login',
      'email': email,
      'password': password,
    });

    final userData = res['user'] as Map<String, dynamic>;
    final token = res['token']?.toString();
    return AppUser.fromJson(userData, token: token);
  }

  /// Abmelden
  Future<void> logout(String? token) async {
    if (_storageService.isDemoMode() || token == null) {
      return;
    }
    try {
      await _sendPost({
        'action': 'logout',
        'token': token,
      });
    } catch (_) {}
  }

  // ============================================================================
  // GOOGLE MAPS ENTFERNUNGS- & ROUTENBERECHNUNG (AUTO)
  // ============================================================================

  // Lokaler Cache für Geocoding-Koordinaten [lat, lon]
  static final Map<String, List<double>> _geocodeCache = {
    'musterstraße 12, 10115 berlin': [52.5326, 13.3884],
    'potsdamer platz 1, 10785 berlin': [52.5096, 13.3759],
    'goethestraße 5, 80336 münchen': [48.1372, 11.5580],
    'willy-brandt-platz 2, 81829 münchen': [48.1830, 11.6961],
    'hauptstraße 88, 50667 köln': [50.9375, 6.9603],
    'ottoplatz 1, 50679 köln': [50.9413, 6.9746],
  };

  // Lokaler Cache für berechnete Teilstrecken: "start|ziel" -> (distanceKm, durationSeconds)
  static final Map<String, ({double distanceKm, int durationSeconds})> _legCache = {};

  /// Ermittelt mit Hilfe von Google Maps (über das Backend bzw. Routing-Fallback im Demo-Modus)
  /// die Entfernung zwischen Wohnort und Arbeitsplatz für das Auto in Kilometern.
  Future<double> calculateDrivingDistanceKm({
    required String wohnortAdresse,
    required String arbeitsplatzAdresse,
    String? token,
  }) async {
    final cleanWohnort = wohnortAdresse.trim();
    final cleanArbeitsplatz = arbeitsplatzAdresse.trim();
    if (cleanWohnort.isEmpty || cleanArbeitsplatz.isEmpty) {
      return 0.0;
    }
    if (cleanWohnort.toLowerCase() == cleanArbeitsplatz.toLowerCase()) {
      return 0.0;
    }

    // 1. Im Live-Modus über das Google Apps Script Backend (Maps.newDirectionFinder DRIVING)
    if (!_storageService.isDemoMode()) {
      try {
        final res = await _sendPost({
          'action': 'calculateDistance',
          'token': token,
          'adresse': cleanWohnort,
          'arbeitsplatzAdresse': cleanArbeitsplatz,
        });
        final serverKm = res['entfernungWohnortArbeitsplatz'];
        if (serverKm != null) {
          final parsed = serverKm is num
              ? serverKm.toDouble()
              : double.tryParse(serverKm.toString().replaceAll(',', '.')) ?? 0.0;
          if (parsed > 0) {
            return (parsed * 10).roundToDouble() / 10;
          }
        }
      } catch (_) {
        // Fallback auf direkte Routenberechnung unten
      }
    }

    // 2. Direkte PKW-Routenberechnung (Geocoding + OSRM Driving Route)
    final leg = await calculateDrivingLeg(
      fromAddress: cleanWohnort,
      toAddress: cleanArbeitsplatz,
      token: token,
    );
    return leg.distanceKm;
  }

  /// Ermittelt für eine einzelne Teilstrecke (von Startadresse zu Zieladresse)
  /// die PKW-Entfernung in Kilometern sowie die Fahrtdauer in Sekunden.
  Future<({double distanceKm, int durationSeconds})> calculateDrivingLeg({
    required String fromAddress,
    required String toAddress,
    String? token,
  }) async {
    final cleanFrom = fromAddress.trim();
    final cleanTo = toAddress.trim();
    if (cleanFrom.isEmpty || cleanTo.isEmpty) {
      return (distanceKm: 0.0, durationSeconds: 0);
    }
    if (cleanFrom.toLowerCase() == cleanTo.toLowerCase()) {
      return (distanceKm: 0.0, durationSeconds: 0);
    }

    final cacheKey = '${cleanFrom.toLowerCase()}|${cleanTo.toLowerCase()}';
    final cached = _legCache[cacheKey];
    if (cached != null) {
      return cached;
    }

    // 1. Direkte PKW-Routenberechnung (Geocoding + OSRM Driving Route)
    try {
      final originCoords = await _geocodeAddress(cleanFrom);
      final destCoords = await _geocodeAddress(cleanTo);
      if (originCoords != null && destCoords != null) {
        final routeUri = Uri.parse(
          'https://router.project-osrm.org/route/v1/driving/'
          '${originCoords[1]},${originCoords[0]};${destCoords[1]},${destCoords[0]}'
          '?overview=false',
        );
        final routeRes =
            await http.get(routeUri).timeout(const Duration(seconds: 4));
        if (routeRes.statusCode == 200) {
          final data = jsonDecode(routeRes.body) as Map<String, dynamic>;
          final routes = data['routes'] as List<dynamic>?;
          if (routes != null && routes.isNotEmpty) {
            final routeMap = routes.first as Map<String, dynamic>;
            final distanceMeters = routeMap['distance'] as num?;
            final durationSec = routeMap['duration'] as num?;
            if (distanceMeters != null && distanceMeters > 0) {
              final km = (distanceMeters.toDouble() / 100.0).roundToDouble() / 10.0;
              final finalKm = km > 0 ? km : 0.1;
              final finalSec = (durationSec != null && durationSec > 0)
                  ? durationSec.round()
                  : math.max(60, (finalKm * 75).round());
              final result = (distanceKm: finalKm, durationSeconds: finalSec);
              _legCache[cacheKey] = result;
              return result;
            }
          }
        }
      }
    } catch (_) {
      // Offline- oder CORS-Fallback unten
    }

    // 2. Deterministischer Fallback (z. B. im Offline-Demo-Modus)
    final fallback = _fallbackDrivingLeg(cleanFrom, cleanTo);
    _legCache[cacheKey] = fallback;
    return fallback;
  }

  Future<List<double>?> _geocodeAddress(String address) async {
    final key = address.trim().toLowerCase();
    if (key.isEmpty) return null;
    if (_geocodeCache.containsKey(key)) {
      return _geocodeCache[key];
    }

    try {
      final uri = Uri.parse('https://nominatim.openstreetmap.org/search').replace(
        queryParameters: {
          'q': address,
          'format': 'json',
          'limit': '1',
        },
      );
      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List<dynamic>;
        if (list.isNotEmpty) {
          final first = list.first as Map<String, dynamic>;
          final lat = double.tryParse(first['lat']?.toString() ?? '');
          final lon = double.tryParse(first['lon']?.toString() ?? '');
          if (lat != null && lon != null) {
            final coords = [lat, lon];
            _geocodeCache[key] = coords;
            return coords;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static double _haversineKm(List<double> c1, List<double> c2) {
    const r = 6371.0;
    final dLat = (c2[0] - c1[0]) * math.pi / 180.0;
    final dLon = (c2[1] - c1[1]) * math.pi / 180.0;
    final lat1 = c1[0] * math.pi / 180.0;
    final lat2 = c2[0] * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static ({double distanceKm, int durationSeconds}) _fallbackDrivingLeg(
    String fromAddress,
    String toAddress,
  ) {
    final w = fromAddress.trim().toLowerCase();
    final a = toAddress.trim().toLowerCase();
    if (w.isEmpty || a.isEmpty || w == a) {
      return (distanceKm: 0.0, durationSeconds: 0);
    }

    // Bekannte Demo-Routen (Wohnort -> Arbeitsplatz)
    if (w.contains('musterstraße 12') && a.contains('potsdamer platz 1')) {
      return (distanceKm: 12.5, durationSeconds: 18 * 60);
    }
    if (w.contains('goethestraße 5') && a.contains('willy-brandt-platz 2')) {
      return (distanceKm: 18.0, durationSeconds: 24 * 60);
    }
    if (w.contains('hauptstraße 88') && a.contains('ottoplatz 1')) {
      return (distanceKm: 8.5, durationSeconds: 14 * 60);
    }

    // Falls Koordinaten im Cache bekannt sind: realistische Straßenentfernung + Fahrzeit
    final c1 = _geocodeCache[w];
    final c2 = _geocodeCache[a];
    if (c1 != null && c2 != null) {
      final airKm = _haversineKm(c1, c2);
      final roadKm = ((airKm * 1.24) * 10).roundToDouble() / 10.0;
      final finalKm = roadKm > 0 ? roadKm : 0.5;
      // Durchschnittsgeschwindigkeit abhängig von Distanz (Stadtverkehr vs. Autobahn)
      final speedKmh = finalKm > 80 ? 95.0 : (finalKm > 20 ? 55.0 : 34.0);
      final seconds = math.max(60, ((finalKm / speedKmh) * 3600).round());
      return (distanceKm: finalKm, durationSeconds: seconds);
    }

    final km = _fallbackDrivingDistanceKm(fromAddress, toAddress);
    final speedKmh = km > 20 ? 52.0 : 35.0;
    final seconds = math.max(60, ((km / speedKmh) * 3600).round());
    return (distanceKm: km, durationSeconds: seconds);
  }

  static double _fallbackDrivingDistanceKm(String wohnort, String arbeitsplatz) {
    final w = wohnort.trim().toLowerCase();
    final a = arbeitsplatz.trim().toLowerCase();
    if (w.isEmpty || a.isEmpty || w == a) return 0.0;

    // Bekannte Demo-Routen
    if (w.contains('musterstraße 12') && a.contains('potsdamer platz 1')) {
      return 12.5;
    }
    if (w.contains('goethestraße 5') && a.contains('willy-brandt-platz 2')) {
      return 18.0;
    }
    if (w.contains('hauptstraße 88') && a.contains('ottoplatz 1')) {
      return 8.5;
    }

    // Deterministische Berechnung aus beiden Adressen (zwischen 3,5 km und 38,0 km)
    int hash = 17;
    final combined = '$w|$a';
    for (int i = 0; i < combined.length; i++) {
      hash = (hash * 31 + combined.codeUnitAt(i)) & 0x7fffffff;
    }
    final tenths = 35 + (hash % 346); // 3.5 km .. 38.0 km
    return tenths / 10.0;
  }

  // ============================================================================
  // PERSONENDATENSÄTZE
  // ============================================================================

  /// Alle Personendatensätze abrufen (Jeder authentifizierte User kann alle sehen).
  /// Beim Abruf wird für jede Person, bei der noch kein Wert im Feld
  /// 'Entfernung zum Arbeitsplatz' enthalten ist, die Entfernung ermittelt.
  Future<List<Person>> getPersons(String? token) async {
    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 400));
      for (int i = 0; i < _demoPersons.length; i++) {
        final p = _demoPersons[i];
        if (p.entfernungWohnortArbeitsplatz <= 0 &&
            p.adresse.trim().isNotEmpty &&
            p.arbeitsplatzAdresse.trim().isNotEmpty) {
          final km = await calculateDrivingDistanceKm(
            wohnortAdresse: p.adresse,
            arbeitsplatzAdresse: p.arbeitsplatzAdresse,
            token: token,
          );
          if (km > 0) {
            _demoPersons[i] = p.copyWith(entfernungWohnortArbeitsplatz: km);
          }
        }
      }
      return List<Person>.from(_demoPersons);
    }

    final res = await _sendPost({
      'action': 'getPersons',
      'token': token,
    });

    final rawList = res['persons'] as List<dynamic>? ?? [];
    final persons = rawList.map((item) {
      final map = item as Map<String, dynamic>;
      var person = Person.fromJson(map);
      final extras = _storageService.getPersonExtras(
        personId: person.id,
        userEmail: person.userEmail,
      );
      if (extras != null) {
        final hasServerArbeitsplatz = map.containsKey('arbeitsplatzAdresse') &&
            person.arbeitsplatzAdresse.isNotEmpty;
        final hasServerEntfernung =
            map.containsKey('entfernungWohnortArbeitsplatz') &&
                person.entfernungWohnortArbeitsplatz > 0;
        final hasServerGeschlecht = map.containsKey('geschlecht') &&
            person.geschlecht.isNotEmpty;
        final hasServerMarke = map.containsKey('kfzMarke') &&
            person.kfzMarke.isNotEmpty;
        final hasServerTyp = map.containsKey('kfzTyp') &&
            person.kfzTyp.isNotEmpty;
        final hasServerZusatz = map.containsKey('kfzZusatz') &&
            person.kfzZusatz.isNotEmpty;
        final hasServerBaujahr = map.containsKey('kfzBaujahr') &&
            person.kfzBaujahr.isNotEmpty;
        final hasServerKennzeichen = map.containsKey('kennzeichen') &&
            person.kennzeichen.isNotEmpty;
        final hasServerAnzahlMitfahrer = map.containsKey('anzahlMitfahrer') &&
            person.anzahlMitfahrer > 0;
        final hasServerKostenProKm = map.containsKey('kostenProKm') &&
            person.kostenProKm > 0;
        final hasServerRollen =
            map.containsKey('istFahrer') || map.containsKey('istMitfahrer');
        final hasServerAdressen = person.adressen.isNotEmpty;

        person = person.copyWith(
          geschlecht: hasServerGeschlecht
              ? person.geschlecht
              : extras['geschlecht'] as String?,
          arbeitsplatzAdresse: hasServerArbeitsplatz
              ? person.arbeitsplatzAdresse
              : extras['arbeitsplatzAdresse'] as String?,
          entfernungWohnortArbeitsplatz: hasServerEntfernung
              ? person.entfernungWohnortArbeitsplatz
              : extras['entfernungWohnortArbeitsplatz'] as double?,
          adressen: hasServerAdressen
              ? person.adressen
              : (extras['adressen'] as List<PersonAdresseZeitraum>?),
          kfzMarke: hasServerMarke
              ? person.kfzMarke
              : extras['kfzMarke'] as String?,
          kfzTyp: hasServerTyp
              ? person.kfzTyp
              : extras['kfzTyp'] as String?,
          kfzZusatz: hasServerZusatz
              ? person.kfzZusatz
              : extras['kfzZusatz'] as String?,
          kfzBaujahr: hasServerBaujahr
              ? person.kfzBaujahr
              : extras['kfzBaujahr'] as String?,
          kennzeichen: hasServerKennzeichen
              ? person.kennzeichen
              : extras['kennzeichen'] as String?,
          anzahlMitfahrer: hasServerAnzahlMitfahrer
              ? person.anzahlMitfahrer
              : extras['anzahlMitfahrer'] as int?,
          kostenProKm: hasServerKostenProKm
              ? person.kostenProKm
              : extras['kostenProKm'] as double?,
          istFahrer: hasServerRollen
              ? person.istFahrer
              : extras['istFahrer'] as bool?,
          istMitfahrer: hasServerRollen
              ? person.istMitfahrer
              : extras['istMitfahrer'] as bool?,
        );
      }
      return person;
    }).toList();

    // Für jede Person ohne Wert im Feld 'Entfernung zum Arbeitsplatz' berechnen
    for (int i = 0; i < persons.length; i++) {
      final p = persons[i];
      if (p.entfernungWohnortArbeitsplatz <= 0 &&
          p.adresse.trim().isNotEmpty &&
          p.arbeitsplatzAdresse.trim().isNotEmpty) {
        final km = await calculateDrivingDistanceKm(
          wohnortAdresse: p.adresse,
          arbeitsplatzAdresse: p.arbeitsplatzAdresse,
          token: token,
        );
        if (km > 0) {
          final updatedPerson = p.copyWith(entfernungWohnortArbeitsplatz: km);
          persons[i] = updatedPerson;
          await _storageService.savePersonExtras(
            personId: updatedPerson.id,
            userEmail: updatedPerson.userEmail,
            arbeitsplatzAdresse: updatedPerson.arbeitsplatzAdresse,
            entfernungWohnortArbeitsplatz: km,
            adressen: updatedPerson.adressen,
            geschlecht: updatedPerson.geschlecht,
            kfzMarke: updatedPerson.kfzMarke,
            kfzTyp: updatedPerson.kfzTyp,
            kfzZusatz: updatedPerson.kfzZusatz,
            kfzBaujahr: updatedPerson.kfzBaujahr,
            kennzeichen: updatedPerson.kennzeichen,
            anzahlMitfahrer: updatedPerson.anzahlMitfahrer,
            kostenProKm: updatedPerson.kostenProKm,
            istFahrer: updatedPerson.istFahrer,
            istMitfahrer: updatedPerson.istMitfahrer,
          );
        }
      }
    }

    return persons;
  }

  /// Bereitet die zeitlich abgegrenzten Adress-Einträge einer Person auf und berechnet fehlende Entfernungen.
  Future<List<PersonAdresseZeitraum>> _preparePersonAdressen({
    required String personId,
    required String adresse,
    required String arbeitsplatzAdresse,
    required double entfernungWohnortArbeitsplatz,
    List<PersonAdresseZeitraum>? explicitAdressen,
    List<PersonAdresseZeitraum>? existingAdressen,
    bool addressChanged = false,
    String? adresseGueltigAb,
    String? token,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    List<PersonAdresseZeitraum> working;

    if (explicitAdressen != null && explicitAdressen.isNotEmpty) {
      working = List<PersonAdresseZeitraum>.from(explicitAdressen);
    } else if (existingAdressen != null && existingAdressen.isNotEmpty) {
      working = List<PersonAdresseZeitraum>.from(existingAdressen);
    } else if (adresse.trim().isNotEmpty || arbeitsplatzAdresse.trim().isNotEmpty) {
      working = [
        PersonAdresseZeitraum(
          id: 'padr_${DateTime.now().millisecondsSinceEpoch}_1',
          personId: personId,
          adresse: adresse.trim(),
          arbeitsplatzAdresse: arbeitsplatzAdresse.trim(),
          entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
          datumVon: PersonAdresseZeitraum.formatDateString(adresseGueltigAb ?? ''),
          datumBis: '',
          updatedAt: nowIso,
        ),
      ];
    } else {
      working = [];
    }

    if (addressChanged && working.isNotEmpty) {
      final cleanGueltigAb = PersonAdresseZeitraum.formatDateString(adresseGueltigAb ?? '');
      final gueltigAbDt = PersonAdresseZeitraum.parseDate(cleanGueltigAb);
      final alreadyHasTargetEntry = working.any((item) =>
          item.adresse.trim().toLowerCase() == adresse.trim().toLowerCase() &&
          item.arbeitsplatzAdresse.trim().toLowerCase() == arbeitsplatzAdresse.trim().toLowerCase() &&
          (cleanGueltigAb.isEmpty ||
              PersonAdresseZeitraum.formatDateString(item.datumVon) == cleanGueltigAb));

      if (!alreadyHasTargetEntry) {
        if (gueltigAbDt != null) {
          // Vorherigen offenen/überlappenden Zeitraum einen Tag vor gueltigAb beenden
          final dayBefore = DateTime(gueltigAbDt.year, gueltigAbDt.month, gueltigAbDt.day - 1);
          final dayBeforeStr = PersonAdresseZeitraum.formatDate(dayBefore);
          for (int i = 0; i < working.length; i++) {
            final item = working[i];
            final itemVon = PersonAdresseZeitraum.parseDate(item.datumVon);
            final itemBis = PersonAdresseZeitraum.parseDate(item.datumBis);
            if ((itemVon == null || !itemVon.isAfter(dayBefore)) &&
                (itemBis == null || !itemBis.isBefore(gueltigAbDt))) {
              working[i] = item.copyWith(datumBis: dayBeforeStr, updatedAt: nowIso);
            }
          }
          working.add(
            PersonAdresseZeitraum(
              id: 'padr_${DateTime.now().millisecondsSinceEpoch}_${working.length + 1}',
              personId: personId,
              adresse: adresse.trim(),
              arbeitsplatzAdresse: arbeitsplatzAdresse.trim(),
              entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
              datumVon: cleanGueltigAb,
              datumBis: '',
              updatedAt: nowIso,
            ),
          );
        } else if (explicitAdressen == null || explicitAdressen.isEmpty) {
          // Bestehenden letzten Zeitraum in-place aktualisieren
          final lastIdx = working.length - 1;
          working[lastIdx] = working[lastIdx].copyWith(
            adresse: adresse.trim(),
            arbeitsplatzAdresse: arbeitsplatzAdresse.trim(),
            entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
            updatedAt: nowIso,
          );
        }
      }
    }

    final result = <PersonAdresseZeitraum>[];
    for (int i = 0; i < working.length; i++) {
      final a = working[i];
      var dist = a.entfernungWohnortArbeitsplatz;
      if (dist <= 0 && a.adresse.trim().isNotEmpty && a.arbeitsplatzAdresse.trim().isNotEmpty) {
        final calc = await calculateDrivingDistanceKm(
          wohnortAdresse: a.adresse,
          arbeitsplatzAdresse: a.arbeitsplatzAdresse,
          token: token,
        );
        if (calc > 0) dist = calc;
      }
      result.add(
        a.copyWith(
          id: a.id.trim().isNotEmpty
              ? a.id.trim()
              : 'padr_${DateTime.now().millisecondsSinceEpoch}_${i + 1}',
          personId: personId.isNotEmpty ? personId : a.personId,
          entfernungWohnortArbeitsplatz: dist,
          updatedAt: a.updatedAt ?? nowIso,
        ),
      );
    }
    return result;
  }

  /// Eigenen Personendatensatz anlegen
  Future<Person> createPerson({
    required String? token,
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
    if (adresse.trim().isNotEmpty &&
        arbeitsplatzAdresse.trim().isNotEmpty &&
        entfernungWohnortArbeitsplatz <= 0) {
      final calculated = await calculateDrivingDistanceKm(
        wohnortAdresse: adresse,
        arbeitsplatzAdresse: arbeitsplatzAdresse,
        token: token,
      );
      if (calculated > 0) {
        entfernungWohnortArbeitsplatz = calculated;
      }
    }

    final tempPersonId = 'person_demo_${DateTime.now().millisecondsSinceEpoch}';
    final preparedAdressen = await _preparePersonAdressen(
      personId: tempPersonId,
      adresse: adresse,
      arbeitsplatzAdresse: arbeitsplatzAdresse,
      entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
      explicitAdressen: adressen,
      adresseGueltigAb: adresseGueltigAb,
      token: token,
    );

    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 600));
      // Prüfen, ob bereits einer existiert
      final hasAlready = _demoPersons.any(
        (p) => p.userEmail.toLowerCase() == currentUser.email.toLowerCase() || p.userId == currentUser.id,
      );
      if (hasAlready) {
        throw Exception('Sie haben bereits einen Personendatensatz angelegt. Bitte nutzen Sie "Bearbeiten".');
      }

      final newPerson = Person(
        id: tempPersonId,
        userId: currentUser.id,
        userEmail: currentUser.email,
        name: name.trim(),
        vorname: vorname.trim(),
        geschlecht: geschlecht.trim(),
        email: email.trim(),
        telefonnummer: telefonnummer.trim(),
        adresse: adresse.trim(),
        arbeitsplatzAdresse: arbeitsplatzAdresse.trim(),
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        adressen: preparedAdressen,
        kfzMarke: kfzMarke.trim(),
        kfzTyp: kfzTyp.trim(),
        kfzZusatz: kfzZusatz.trim(),
        kfzBaujahr: kfzBaujahr.trim(),
        kennzeichen: kennzeichen.trim(),
        anzahlMitfahrer: anzahlMitfahrer,
        kostenProKm: kostenProKm,
        istFahrer: istFahrer,
        istMitfahrer: istMitfahrer,
        updatedAt: DateTime.now().toIso8601String(),
      );
      _demoPersons.insert(0, newPerson);
      return newPerson;
    }

    final cleanArbeitsplatz = arbeitsplatzAdresse.trim();
    final cleanGeschlecht = geschlecht.trim();
    final cleanMarke = kfzMarke.trim();
    final cleanTyp = kfzTyp.trim();
    final cleanZusatz = kfzZusatz.trim();
    final cleanBaujahr = kfzBaujahr.trim();
    final cleanKennzeichen = kennzeichen.trim();
    final combinedFahrzeugtyp = [
      if (cleanMarke.isNotEmpty) cleanMarke,
      if (cleanTyp.isNotEmpty) cleanTyp,
      if (cleanZusatz.isNotEmpty) cleanZusatz,
      if (cleanBaujahr.isNotEmpty) 'Bj. $cleanBaujahr',
    ].join(' ');

    final res = await _sendPost({
      'action': 'createPerson',
      'token': token,
      'name': name,
      'vorname': vorname,
      'geschlecht': cleanGeschlecht,
      'email': email,
      'telefonnummer': telefonnummer,
      'adresse': adresse,
      'arbeitsplatzAdresse': cleanArbeitsplatz,
      'entfernungWohnortArbeitsplatz': entfernungWohnortArbeitsplatz,
      'adressen': preparedAdressen.map((a) => a.toJson()).toList(),
      'kfzMarke': cleanMarke,
      'kfzTyp': cleanTyp,
      'kfzZusatz': cleanZusatz,
      'kfzBaujahr': cleanBaujahr,
      'fahrzeugtyp': combinedFahrzeugtyp,
      'kennzeichen': cleanKennzeichen,
      'anzahlMitfahrer': anzahlMitfahrer,
      'kostenProKm': kostenProKm,
      'istFahrer': istFahrer,
      'istMitfahrer': istMitfahrer,
    });

    final personData = res['person'] as Map<String, dynamic>;
    var created = Person.fromJson(personData);
    if (created.adressen.isEmpty && preparedAdressen.isNotEmpty) {
      created = created.copyWith(
        adressen: preparedAdressen.map((a) => a.copyWith(personId: created.id)).toList(),
      );
    }
    if (created.arbeitsplatzAdresse.isEmpty && cleanArbeitsplatz.isNotEmpty) {
      created = created.copyWith(arbeitsplatzAdresse: cleanArbeitsplatz);
    }
    if (created.entfernungWohnortArbeitsplatz == 0 && entfernungWohnortArbeitsplatz > 0) {
      created = created.copyWith(
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
      );
    }
    if (created.geschlecht.isEmpty && cleanGeschlecht.isNotEmpty) {
      created = created.copyWith(geschlecht: cleanGeschlecht);
    }
    if (!personData.containsKey('kfzMarke') &&
        !personData.containsKey('kfzTyp') &&
        !personData.containsKey('kfzZusatz') &&
        !personData.containsKey('kfzBaujahr')) {
      created = created.copyWith(
        kfzMarke: cleanMarke,
        kfzTyp: cleanTyp,
        kfzZusatz: cleanZusatz,
        kfzBaujahr: cleanBaujahr,
      );
    }
    if (created.kennzeichen.isEmpty && cleanKennzeichen.isNotEmpty) {
      created = created.copyWith(kennzeichen: cleanKennzeichen);
    }
    if (created.anzahlMitfahrer == 0 && anzahlMitfahrer > 0) {
      created = created.copyWith(anzahlMitfahrer: anzahlMitfahrer);
    }
    if (created.kostenProKm == 0 && kostenProKm > 0) {
      created = created.copyWith(kostenProKm: kostenProKm);
    }
    if (!personData.containsKey('istFahrer') && !personData.containsKey('istMitfahrer')) {
      created = created.copyWith(istFahrer: istFahrer, istMitfahrer: istMitfahrer);
    }
    await _storageService.savePersonExtras(
      personId: created.id,
      userEmail: created.userEmail.isNotEmpty ? created.userEmail : currentUser.email,
      arbeitsplatzAdresse: cleanArbeitsplatz,
      entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
      adressen: created.adressen,
      geschlecht: cleanGeschlecht,
      kfzMarke: cleanMarke,
      kfzTyp: cleanTyp,
      kfzZusatz: cleanZusatz,
      kfzBaujahr: cleanBaujahr,
      kennzeichen: cleanKennzeichen,
      anzahlMitfahrer: anzahlMitfahrer,
      kostenProKm: kostenProKm,
      istFahrer: istFahrer,
      istMitfahrer: istMitfahrer,
    );
    return created;
  }

  /// Eigenen Personendatensatz bearbeiten
  /// WICHTIG: Server prüft, ob der Datensatz dem angemeldeten User gehört!
  Future<Person> updatePerson({
    required String? token,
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
    bool addressChanged = false,
  }) async {
    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 600));
      final index = _demoPersons.indexWhere((p) => p.id == id);
      if (index == -1) {
        throw Exception('Personendatensatz nicht gefunden.');
      }

      final existing = _demoPersons[index];
      // SICHERHEITSPRÜFUNG: Darf der angemeldete Benutzer diesen Datensatz ändern?
      final isOwner = existing.userEmail.toLowerCase() == currentUser.email.toLowerCase() ||
                      existing.userId == currentUser.id;
      if (!isOwner) {
        throw Exception('Zugriff verweigert: Sie können nur Ihren eigenen Personendatensatz ändern.');
      }

      final hasAddressChanged = addressChanged ||
          existing.adresse.trim().toLowerCase() != adresse.trim().toLowerCase() ||
          existing.arbeitsplatzAdresse.trim().toLowerCase() !=
              arbeitsplatzAdresse.trim().toLowerCase();

      if (adresse.trim().isNotEmpty &&
          arbeitsplatzAdresse.trim().isNotEmpty &&
          (hasAddressChanged || entfernungWohnortArbeitsplatz <= 0)) {
        final calculated = await calculateDrivingDistanceKm(
          wohnortAdresse: adresse,
          arbeitsplatzAdresse: arbeitsplatzAdresse,
          token: token,
        );
        if (calculated > 0) {
          entfernungWohnortArbeitsplatz = calculated;
        }
      } else if (hasAddressChanged &&
          (adresse.trim().isEmpty || arbeitsplatzAdresse.trim().isEmpty)) {
        entfernungWohnortArbeitsplatz = 0.0;
      }

      final preparedAdressen = await _preparePersonAdressen(
        personId: id,
        adresse: adresse,
        arbeitsplatzAdresse: arbeitsplatzAdresse,
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        explicitAdressen: adressen,
        existingAdressen: existing.effektiveAdressen,
        addressChanged: hasAddressChanged,
        adresseGueltigAb: adresseGueltigAb,
        token: token,
      );

      final updated = existing.copyWith(
        name: name.trim(),
        vorname: vorname.trim(),
        geschlecht: geschlecht.trim(),
        email: email.trim(),
        telefonnummer: telefonnummer.trim(),
        adresse: adresse.trim(),
        arbeitsplatzAdresse: arbeitsplatzAdresse.trim(),
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        adressen: preparedAdressen,
        kfzMarke: kfzMarke.trim(),
        kfzTyp: kfzTyp.trim(),
        kfzZusatz: kfzZusatz.trim(),
        kfzBaujahr: kfzBaujahr.trim(),
        kennzeichen: kennzeichen.trim(),
        anzahlMitfahrer: anzahlMitfahrer,
        kostenProKm: kostenProKm,
        istFahrer: istFahrer,
        istMitfahrer: istMitfahrer,
        updatedAt: DateTime.now().toIso8601String(),
      );
      _demoPersons[index] = updated;
      return updated;
    }

    final cleanArbeitsplatz = arbeitsplatzAdresse.trim();
    final cleanGeschlecht = geschlecht.trim();
    final cleanMarke = kfzMarke.trim();
    final cleanTyp = kfzTyp.trim();
    final cleanZusatz = kfzZusatz.trim();
    final cleanBaujahr = kfzBaujahr.trim();
    final cleanKennzeichen = kennzeichen.trim();

    if (adresse.trim().isNotEmpty &&
        cleanArbeitsplatz.isNotEmpty &&
        (addressChanged || entfernungWohnortArbeitsplatz <= 0)) {
      final calculated = await calculateDrivingDistanceKm(
        wohnortAdresse: adresse,
        arbeitsplatzAdresse: cleanArbeitsplatz,
        token: token,
      );
      if (calculated > 0) {
        entfernungWohnortArbeitsplatz = calculated;
      }
    }

    final existingExtras = _storageService.getPersonExtras(
      personId: id,
      userEmail: currentUser.email,
    );
    final preparedAdressen = await _preparePersonAdressen(
      personId: id,
      adresse: adresse,
      arbeitsplatzAdresse: cleanArbeitsplatz,
      entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
      explicitAdressen: adressen,
      existingAdressen: existingExtras?['adressen'] as List<PersonAdresseZeitraum>?,
      addressChanged: addressChanged,
      adresseGueltigAb: adresseGueltigAb,
      token: token,
    );

    final combinedFahrzeugtyp = [
      if (cleanMarke.isNotEmpty) cleanMarke,
      if (cleanTyp.isNotEmpty) cleanTyp,
      if (cleanZusatz.isNotEmpty) cleanZusatz,
      if (cleanBaujahr.isNotEmpty) 'Bj. $cleanBaujahr',
    ].join(' ');

    final res = await _sendPost({
      'action': 'updatePerson',
      'token': token,
      'id': id,
      'name': name,
      'vorname': vorname,
      'geschlecht': cleanGeschlecht,
      'email': email,
      'telefonnummer': telefonnummer,
      'adresse': adresse,
      'arbeitsplatzAdresse': cleanArbeitsplatz,
      'entfernungWohnortArbeitsplatz': entfernungWohnortArbeitsplatz,
      'adressen': preparedAdressen.map((a) => a.toJson()).toList(),
      'addressChanged': addressChanged,
      'kfzMarke': cleanMarke,
      'kfzTyp': cleanTyp,
      'kfzZusatz': cleanZusatz,
      'kfzBaujahr': cleanBaujahr,
      'fahrzeugtyp': combinedFahrzeugtyp,
      'kennzeichen': cleanKennzeichen,
      'anzahlMitfahrer': anzahlMitfahrer,
      'kostenProKm': kostenProKm,
      'istFahrer': istFahrer,
      'istMitfahrer': istMitfahrer,
    });

    final personData = res['person'] as Map<String, dynamic>;
    var updated = Person.fromJson(personData);
    if (updated.adressen.isEmpty && preparedAdressen.isNotEmpty) {
      updated = updated.copyWith(adressen: preparedAdressen);
    }
    if (updated.arbeitsplatzAdresse.isEmpty && cleanArbeitsplatz.isNotEmpty) {
      updated = updated.copyWith(arbeitsplatzAdresse: cleanArbeitsplatz);
    }
    if (updated.entfernungWohnortArbeitsplatz == 0 && entfernungWohnortArbeitsplatz > 0) {
      updated = updated.copyWith(
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
      );
    }
    if (updated.geschlecht.isEmpty && cleanGeschlecht.isNotEmpty) {
      updated = updated.copyWith(geschlecht: cleanGeschlecht);
    }
    if (!personData.containsKey('kfzMarke') &&
        !personData.containsKey('kfzTyp') &&
        !personData.containsKey('kfzZusatz') &&
        !personData.containsKey('kfzBaujahr')) {
      updated = updated.copyWith(
        kfzMarke: cleanMarke,
        kfzTyp: cleanTyp,
        kfzZusatz: cleanZusatz,
        kfzBaujahr: cleanBaujahr,
      );
    }
    if (updated.kennzeichen.isEmpty && cleanKennzeichen.isNotEmpty) {
      updated = updated.copyWith(kennzeichen: cleanKennzeichen);
    }
    if (updated.anzahlMitfahrer == 0 && anzahlMitfahrer > 0) {
      updated = updated.copyWith(anzahlMitfahrer: anzahlMitfahrer);
    }
    if (updated.kostenProKm == 0 && kostenProKm > 0) {
      updated = updated.copyWith(kostenProKm: kostenProKm);
    }
    if (!personData.containsKey('istFahrer') && !personData.containsKey('istMitfahrer')) {
      updated = updated.copyWith(istFahrer: istFahrer, istMitfahrer: istMitfahrer);
    }
    await _storageService.savePersonExtras(
      personId: updated.id.isNotEmpty ? updated.id : id,
      userEmail: updated.userEmail.isNotEmpty ? updated.userEmail : currentUser.email,
      arbeitsplatzAdresse: cleanArbeitsplatz,
      entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
      adressen: updated.adressen,
      geschlecht: cleanGeschlecht,
      kfzMarke: cleanMarke,
      kfzTyp: cleanTyp,
      kfzZusatz: cleanZusatz,
      kfzBaujahr: cleanBaujahr,
      kennzeichen: cleanKennzeichen,
      anzahlMitfahrer: anzahlMitfahrer,
      kostenProKm: kostenProKm,
      istFahrer: istFahrer,
      istMitfahrer: istMitfahrer,
    );
    return updated;
  }

  // ============================================================================
  // FAHRGEMEINSCHAFTEN & ROUTENOPTIMIERUNG (MITFAHRER-REIHENFOLGE)
  // ============================================================================

  /// Erstellt das einheitliche JSON-Payload zum Speichern einer Fahrgemeinschaft inkl.
  /// zeitlich abgegrenzter Teilnehmer ('Teilnehmer'), Option-B-Fahrstrecken ('Fahrstrecken')
  /// und Monatsabrechnungen ('Monatsabrechnungen').
  Map<String, dynamic> _buildFahrgemeinschaftPayload(
    Fahrgemeinschaft fg, {
    required String action,
    String? token,
    List<Person> allePersonen = const [],
  }) {
    return {
      'action': action,
      'token': token,
      if (fg.id.isNotEmpty) 'id': fg.id,
      'datumVon': fg.datumVon,
      'datumBis': fg.datumBis,
      'fahrerId': fg.fahrerId,
      'teilnehmer': fg.teilnehmerEintraege.map((t) => t.toJson()).toList(),
      'teilnehmerIds': fg.teilnehmerIds,
      'mitfahrerIds': fg.mitfahrerIds,
      'fahrstrecken': fg.fahrstrecken.map((f) => f.toJson()).toList(),
      'fahrstreckenRows': fg.getFahrstreckenSheetRows(allePersonen: allePersonen),
      'mitfahrerRouten': fg.mitfahrerRouten.map((r) => r.toJson()).toList(),
      'gesamtEntfernungKm': fg.gesamtEntfernungKm,
      'gesamtZeitdauerMinuten': fg.gesamtZeitdauerMinuten,
      'monatsAbrechnungen': fg.monatsAbrechnungen.map((a) => a.toJson()).toList(),
    };
  }

  /// Ermittelt die optimale Route (Abhol-Reihenfolge, Teilstrecken-km, Zeitdauer & letzte Etappe
  /// zum Arbeitsplatz) für einen einzelnen zeitlich abgegrenzten Fahrstrecken-Zeitraum.
  /// Verwendet dabei die am Stichtag (slice.datumVon) gültigen Adressen jeder Person.
  Future<FahrstreckeZeitraum> _calculateOptimalRouteForSlice({
    required FahrstreckeZeitraum slice,
    required List<String> activeMitfahrerIds,
    required List<Person> allePersonen,
    String? token,
  }) async {
    final personById = <String, Person>{
      for (final p in allePersonen) p.id: p,
    };
    final sliceStart = Fahrgemeinschaft.parseDate(slice.datumVon) ?? DateTime.now();
    final fahrer = personById[slice.fahrerId];
    final mitfahrerList = activeMitfahrerIds
        .map((mid) => personById[mid])
        .whereType<Person>()
        .where((p) => p.id != slice.fahrerId)
        .toList();

    final nowIso = DateTime.now().toIso8601String();

    if (fahrer == null) {
      return slice.copyWith(
        mitfahrerRouten: const [],
        letzteEtappeArbeitsplatzKm: 0.0,
        letzteEtappeArbeitsplatzMinuten: 0,
        letzteEtappeArbeitsplatzSekunden: 0,
        gesamtEntfernungKm: null,
        gesamtZeitdauerMinuten: null,
        berechnetAm: nowIso,
        updatedAt: nowIso,
      );
    }

    final fahrerAdr = fahrer.getAdresseForDate(sliceStart);
    final fahrerAdresse =
        slice.fahrerAdresse.trim().isNotEmpty ? slice.fahrerAdresse.trim() : fahrerAdr.adresse.trim();
    var zielAdresse =
        slice.zielAdresse.trim().isNotEmpty ? slice.zielAdresse.trim() : fahrerAdr.arbeitsplatzAdresse.trim();
    if (zielAdresse.isEmpty) {
      for (final m in mitfahrerList) {
        final mWork = m.getAdresseForDate(sliceStart).arbeitsplatzAdresse.trim();
        if (mWork.isNotEmpty) {
          zielAdresse = mWork;
          break;
        }
      }
    }

    if (mitfahrerList.isEmpty) {
      return slice.copyWith(
        fahrerName: fahrer.fullName,
        fahrerAdresse: fahrerAdresse,
        zielAdresse: zielAdresse,
        mitfahrerRouten: const [],
        letzteEtappeArbeitsplatzKm: 0.0,
        letzteEtappeArbeitsplatzMinuten: 0,
        letzteEtappeArbeitsplatzSekunden: 0,
        gesamtEntfernungKm:
            fahrerAdr.entfernungWohnortArbeitsplatz > 0 ? fahrerAdr.entfernungWohnortArbeitsplatz : null,
        gesamtZeitdauerMinuten: null,
        berechnetAm: nowIso,
        updatedAt: nowIso,
      );
    }

    // 1. Im Live-Modus über Google Apps Script (Maps.newDirectionFinder mit optimizeWaypoints)
    if (!_storageService.isDemoMode()) {
      try {
        final res = await _sendPost({
          'action': 'calculateFahrgemeinschaftRoute',
          'token': token,
          'persistOnServer': false,
          'zielAdresse': zielAdresse,
          'fahrer': {
            'id': fahrer.id,
            'name': fahrer.fullName,
            'adresse': fahrerAdresse,
            'arbeitsplatzAdresse': zielAdresse,
          },
          'mitfahrer': mitfahrerList.map((m) {
            final mAdr = m.getAdresseForDate(sliceStart);
            return {
              'id': m.id,
              'name': m.fullName,
              'adresse': mAdr.adresse,
              'arbeitsplatzAdresse': mAdr.arbeitsplatzAdresse,
            };
          }).toList(),
        });

        final rawRouten = res['mitfahrerRouten'] as List<dynamic>?;
        if (rawRouten != null && rawRouten.isNotEmpty) {
          final parsedRouten = rawRouten
              .whereType<Map>()
              .map((m) => MitfahrerRouteInfo.fromJson(Map<String, dynamic>.from(m)))
              .toList();
          final lastKmServer = (res['letzteEtappeArbeitsplatzKm'] is num)
              ? (res['letzteEtappeArbeitsplatzKm'] as num).toDouble()
              : 0.0;
          final lastMinServer = (res['letzteEtappeArbeitsplatzMinuten'] is num)
              ? (res['letzteEtappeArbeitsplatzMinuten'] as num).round()
              : 0;
          final lastSekServer = (res['letzteEtappeArbeitsplatzSekunden'] is num)
              ? (res['letzteEtappeArbeitsplatzSekunden'] as num).round()
              : lastMinServer * 60;

          var resolvedLastKm = lastKmServer;
          if (resolvedLastKm <= 0 && parsedRouten.isNotEmpty) {
            final lastM = personById[parsedRouten.last.mitfahrerId];
            final lastMAdr = lastM?.getAdresseForDate(sliceStart);
            if (lastMAdr != null && lastMAdr.entfernungWohnortArbeitsplatz > 0) {
              resolvedLastKm = lastMAdr.entfernungWohnortArbeitsplatz;
            }
          }

          return slice.copyWith(
            fahrerName: fahrer.fullName,
            fahrerAdresse: fahrerAdresse,
            zielAdresse: zielAdresse,
            mitfahrerRouten: parsedRouten,
            letzteEtappeArbeitsplatzKm: resolvedLastKm,
            letzteEtappeArbeitsplatzMinuten: lastMinServer,
            letzteEtappeArbeitsplatzSekunden: lastSekServer,
            gesamtEntfernungKm: (res['gesamtEntfernungKm'] is num)
                ? (res['gesamtEntfernungKm'] as num).toDouble()
                : null,
            gesamtZeitdauerMinuten: (res['gesamtZeitdauerMinuten'] is num)
                ? (res['gesamtZeitdauerMinuten'] as num).round()
                : null,
            berechnetAm: nowIso,
            updatedAt: nowIso,
          );
        }
      } catch (_) {
        // Fallback auf Client-Routenoptimierung unten
      }
    }

    // 2. Client-seitige Routenoptimierung (OSRM / Geocoding / deterministischer Fallback)
    final candidateOrders = _generateCandidateOrders(mitfahrerList);

    List<Person> bestOrder = mitfahrerList;
    int bestTotalSeconds = 0x7fffffff;
    double bestTotalKm = double.infinity;

    for (final order in candidateOrders) {
      int totalSec = 0;
      double totalKm = 0.0;
      String currentAddr = fahrerAdresse;

      for (final m in order) {
        final mAddr = m.getAdresseForDate(sliceStart).adresse;
        final leg = await calculateDrivingLeg(
          fromAddress: currentAddr,
          toAddress: mAddr,
          token: token,
        );
        totalSec += leg.durationSeconds;
        totalKm += leg.distanceKm;
        currentAddr = mAddr;
      }

      if (zielAdresse.isNotEmpty) {
        final finalLeg = await calculateDrivingLeg(
          fromAddress: currentAddr,
          toAddress: zielAdresse,
          token: token,
        );
        totalSec += finalLeg.durationSeconds;
        totalKm += finalLeg.distanceKm;
      }

      if (totalSec < bestTotalSeconds ||
          (totalSec == bestTotalSeconds && totalKm < bestTotalKm)) {
        bestTotalSeconds = totalSec;
        bestTotalKm = totalKm;
        bestOrder = order;
      }
    }

    // Routen-Informationen pro Mitfahrer in der ermittelten optimalen Reihenfolge aufbauen
    final routenInfos = <MitfahrerRouteInfo>[];
    for (int i = 0; i < bestOrder.length; i++) {
      final currentMitfahrer = bestOrder[i];
      final isFirst = i == 0;
      final prevPerson = isFirst ? fahrer : bestOrder[i - 1];
      final prevAddr =
          isFirst ? fahrerAdresse : prevPerson.getAdresseForDate(sliceStart).adresse;
      final curAddr = currentMitfahrer.getAdresseForDate(sliceStart).adresse;

      final leg = await calculateDrivingLeg(
        fromAddress: prevAddr,
        toAddress: curAddr,
        token: token,
      );

      final durationMin =
          leg.durationSeconds > 0 ? math.max(1, (leg.durationSeconds / 60.0).round()) : 0;

      routenInfos.add(
        MitfahrerRouteInfo(
          mitfahrerId: currentMitfahrer.id,
          reihenfolge: i + 1,
          vonPersonId: prevPerson.id,
          vonPersonName: prevPerson.fullName,
          vonIstFahrer: isFirst,
          vonAdresse: prevAddr,
          nachAdresse: curAddr,
          entfernungKm: (leg.distanceKm * 10).roundToDouble() / 10.0,
          zeitdauerMinuten: durationMin,
          zeitdauerSekunden: leg.durationSeconds,
        ),
      );
    }

    // Abschließende Etappe: letzter Mitfahrer -> Arbeitsplatz
    double lastEtappeKm = 0.0;
    int lastEtappeMin = 0;
    int lastEtappeSek = 0;
    final lastMitfahrer = bestOrder.last;
    final lastMAdr = lastMitfahrer.getAdresseForDate(sliceStart);
    final lastZiel = zielAdresse.isNotEmpty ? zielAdresse : lastMAdr.arbeitsplatzAdresse;
    if (lastMAdr.adresse.trim().isNotEmpty && lastZiel.trim().isNotEmpty) {
      final lastLeg = await calculateDrivingLeg(
        fromAddress: lastMAdr.adresse,
        toAddress: lastZiel,
        token: token,
      );
      lastEtappeKm = (lastLeg.distanceKm * 10).roundToDouble() / 10.0;
      lastEtappeSek = lastLeg.durationSeconds;
      lastEtappeMin =
          lastLeg.durationSeconds > 0 ? math.max(1, (lastLeg.durationSeconds / 60.0).round()) : 0;
    }
    if (lastMAdr.entfernungWohnortArbeitsplatz > 0 &&
        (lastZiel.trim().toLowerCase() == lastMAdr.arbeitsplatzAdresse.trim().toLowerCase() ||
            lastEtappeKm <= 0)) {
      lastEtappeKm = lastMAdr.entfernungWohnortArbeitsplatz;
    }

    final roundedTotalKm =
        bestTotalKm.isFinite ? (bestTotalKm * 10).roundToDouble() / 10.0 : null;
    final roundedTotalMin = bestTotalSeconds < 0x7fffffff && bestTotalSeconds > 0
        ? math.max(1, (bestTotalSeconds / 60.0).round())
        : null;

    return slice.copyWith(
      fahrerName: fahrer.fullName,
      fahrerAdresse: fahrerAdresse,
      zielAdresse: zielAdresse,
      mitfahrerRouten: routenInfos,
      letzteEtappeArbeitsplatzKm: lastEtappeKm,
      letzteEtappeArbeitsplatzMinuten: lastEtappeMin,
      letzteEtappeArbeitsplatzSekunden: lastEtappeSek,
      gesamtEntfernungKm: roundedTotalKm,
      gesamtZeitdauerMinuten: roundedTotalMin,
      berechnetAm: nowIso,
      updatedAt: nowIso,
    );
  }

  /// Ermittelt für eine Fahrgemeinschaft vollautomatisch alle zeitlich abgegrenzten
  /// Fahrstrecken-Zeiträume (aus Mitgliedschafts-Zeiträumen, Fahrerwechseln & Adresswechseln).
  ///
  /// Es werden NUR die von einer Änderung betroffenen bzw. noch nicht ermittelten
  /// Fahrstreckenzeiträume neu berechnet (es sei denn [forceRecalculateAll] ist true).
  /// Nach einer Änderung werden die Monatsabrechnungen der Fahrgemeinschaft automatisch neu berechnet.
  Future<Fahrgemeinschaft> calculateOptimalRouteForFahrgemeinschaft({
    required Fahrgemeinschaft fahrgemeinschaft,
    required List<Person> allePersonen,
    String? token,
    bool persist = true,
    bool forceRecalculateAll = false,
  }) async {
    final plan = fahrgemeinschaft.generateFahrstreckenPlan(allePersonen);
    final updatedFahrstrecken = <FahrstreckeZeitraum>[];
    var anyRouteRecalculated = false;

    for (final entry in plan.eintraege) {
      if (forceRecalculateAll || entry.needsRouteCalculation) {
        final computed = await _calculateOptimalRouteForSlice(
          slice: entry.strecke,
          activeMitfahrerIds: entry.activeMitfahrerIds,
          allePersonen: allePersonen,
          token: token,
        );
        updatedFahrstrecken.add(computed);
        anyRouteRecalculated = true;
      } else {
        // Unbetroffener Fahrstrecken-Zeitraum -> bestehende Route unverändert übernehmen!
        updatedFahrstrecken.add(entry.strecke);
      }
    }

    // Aktuelle Fahrstrecke für Legacy-Projektion (mitfahrerRouten, teilnehmerIds, Gesamt-km/min)
    final now = DateTime.now();
    FahrstreckeZeitraum? activeFs;
    for (final fs in updatedFahrstrecken) {
      if (fs.istGueltigAm(now)) {
        activeFs = fs;
        break;
      }
    }
    activeFs ??= updatedFahrstrecken.isNotEmpty ? updatedFahrstrecken.last : null;

    final resolvedFahrerId = activeFs != null && activeFs.fahrerId.isNotEmpty
        ? activeFs.fahrerId
        : fahrgemeinschaft.fahrerId;
    final resolvedRouten = activeFs?.mitfahrerRouten ?? const <MitfahrerRouteInfo>[];
    final orderedTeilnehmerIds = <String>[
      if (resolvedFahrerId.isNotEmpty) resolvedFahrerId,
      ...resolvedRouten.map((r) => r.mitfahrerId),
      ...fahrgemeinschaft.alleBeteiligtenPersonIds.where(
        (id) => id != resolvedFahrerId && !resolvedRouten.any((r) => r.mitfahrerId == id),
      ),
    ];

    var optimizedFg = fahrgemeinschaft.copyWith(
      fahrerId: resolvedFahrerId,
      teilnehmerIds: orderedTeilnehmerIds,
      teilnehmerListe: fahrgemeinschaft.teilnehmerEintraege,
      fahrstrecken: updatedFahrstrecken,
      mitfahrerRouten: resolvedRouten,
      gesamtEntfernungKm: activeFs?.gesamtEntfernungKm,
      gesamtZeitdauerMinuten: activeFs?.gesamtZeitdauerMinuten,
      updatedAt: (plan.hasChanges || anyRouteRecalculated)
          ? DateTime.now().toIso8601String()
          : fahrgemeinschaft.updatedAt,
    );

    // Nach einer Änderung der Fahrstreckenzeiträume (oder bei fehlenden abgeschlossenen Abrechnungen)
    // die Monatsabrechnungen der Fahrgemeinschaft automatisch neu berechnen
    if (plan.hasChanges ||
        anyRouteRecalculated ||
        forceRecalculateAll ||
        optimizedFg.monatsAbrechnungen.isEmpty ||
        optimizedFg
            .getAbgeschlosseneMonateImZeitraum()
            .any((m) => optimizedFg.getAbrechnungForMonat(m) == null)) {
      optimizedFg = await _recalculateAbrechnungenForFg(
        fg: optimizedFg,
        allePersonen: allePersonen,
        token: token,
      );
    }

    if (persist && optimizedFg.id.isNotEmpty) {
      await _persistFahrgemeinschaftLocally(optimizedFg);
      if (!_storageService.isDemoMode()) {
        try {
          await _sendPost(
            _buildFahrgemeinschaftPayload(
              optimizedFg,
              action: 'updateFahrgemeinschaft',
              token: token,
              allePersonen: allePersonen,
            ),
          );
        } catch (_) {}
      }
    }

    return optimizedFg;
  }

  /// Ermittelt die Entfernung vom letzten Mitfahrer zum Arbeitsplatz (falls bei der Person noch 0 hinterlegt ist).
  Future<double> _resolveLetzteStreckeArbeitsplatzKm({
    required Fahrgemeinschaft fg,
    required List<Person> allePersonen,
    String? token,
  }) async {
    final mitfahrerList = fg.getMitfahrer(allePersonen);
    if (mitfahrerList.isEmpty) return 0.0;
    final lastMitfahrer = mitfahrerList.last;
    if (lastMitfahrer.entfernungWohnortArbeitsplatz > 0) {
      return lastMitfahrer.entfernungWohnortArbeitsplatz;
    }
    final fahrer = fg.getFahrer(allePersonen);
    final zielArbeitsplatz = lastMitfahrer.arbeitsplatzAdresse.trim().isNotEmpty
        ? lastMitfahrer.arbeitsplatzAdresse.trim()
        : (fahrer?.arbeitsplatzAdresse.trim() ?? '');
    if (lastMitfahrer.adresse.trim().isNotEmpty && zielArbeitsplatz.isNotEmpty) {
      final km = await calculateDrivingDistanceKm(
        wohnortAdresse: lastMitfahrer.adresse,
        arbeitsplatzAdresse: zielArbeitsplatz,
        token: token,
      );
      if (km > 0) return km;
    }
    return 0.0;
  }

  /// Aktualisiert automatisch die Monatsabrechnungen einer Fahrgemeinschaft:
  /// - Automatisch werden ausschließlich vollständig in der Vergangenheit liegende Monate
  ///   innerhalb des Gültigkeitszeitraums (datumVon..datumBis) erstellt.
  /// - Bereits manuell erstellte Monatsabrechnungen werden nur beibehalten/aktualisiert,
  ///   sofern sie innerhalb des Gültigkeitszeitraums liegen (und [removeFutureAbrechnungen] false ist).
  Future<Fahrgemeinschaft> _recalculateAbrechnungenForFg({
    required Fahrgemeinschaft fg,
    required List<Person> allePersonen,
    String? extraMonat,
    String? token,
    bool removeFutureAbrechnungen = false,
    DateTime? referenceDate,
  }) async {
    if (allePersonen.isEmpty) {
      return removeFutureAbrechnungen
          ? fg.withoutFutureAbrechnungen(now: referenceDate)
          : fg;
    }

    final fallbackLastKm = await _resolveLetzteStreckeArbeitsplatzKm(
      fg: fg,
      allePersonen: allePersonen,
      token: token,
    );

    // 1. Automatisch nur vollständig abgeschlossene Monate im Gültigkeitszeitraum
    final monateToCalculate = <String>{
      ...fg.getAbgeschlosseneMonateImZeitraum(now: referenceDate),
    };

    // 2. Bereits vorhandene Monatsabrechnungen beibehalten, sofern gültig
    for (final existing in fg.monatsAbrechnungen) {
      final mFormatted = existing.monatFormatted.trim();
      if (mFormatted.isEmpty) continue;
      if (removeFutureAbrechnungen &&
          existing.istGanzOderTeilweiseInZukunft(now: referenceDate)) {
        continue;
      }
      if (fg.isMonatInGueltigkeitszeitraum(existing.monatZahl, existing.jahr)) {
        monateToCalculate.add(mFormatted);
      }
    }

    // 3. Optionaler expliziter Monat (nur wenn gültig)
    if (extraMonat != null && extraMonat.trim().isNotEmpty) {
      final parsed = Fahrgemeinschaft.parseMonatJahr(extraMonat);
      if (parsed != null && fg.isMonatInGueltigkeitszeitraum(parsed.monat, parsed.jahr)) {
        monateToCalculate.add(
          Fahrgemeinschaft.formatMonatJahr(parsed.monat, parsed.jahr),
        );
      }
    }

    final recalculated = <MonatsAbrechnung>[];
    for (final m in monateToCalculate) {
      recalculated.add(
        fg.calculateMonatsAbrechnung(
          monat: m,
          allePersonen: allePersonen,
          letzteStreckeFallbackKm: fallbackLastKm,
        ),
      );
    }
    return fg.copyWith(monatsAbrechnungen: recalculated);
  }

  /// Löscht alle bereits vorhandenen Monatsabrechnungen, die ganz oder teilweise
  /// in der Zukunft liegen (sowohl lokal als auch im Google Apps Script Backend).
  Future<List<Fahrgemeinschaft>> deleteFutureMonatsabrechnungen({
    required List<Fahrgemeinschaft> fahrgemeinschaften,
    String? token,
    bool persist = true,
    DateTime? referenceDate,
  }) async {
    var anyChanged = false;
    final cleanedList = <Fahrgemeinschaft>[];
    final changedIds = <String>{};

    for (final fg in fahrgemeinschaften) {
      final cleaned = fg.withoutFutureAbrechnungen(now: referenceDate);
      if (cleaned.monatsAbrechnungen.length != fg.monatsAbrechnungen.length) {
        anyChanged = true;
        if (cleaned.id.isNotEmpty) {
          changedIds.add(cleaned.id);
        }
      }
      cleanedList.add(cleaned);
    }

    if (persist) {
      if (_storageService.isDemoMode()) {
        _demoFahrgemeinschaften
          ..clear()
          ..addAll(cleanedList);
      }
      await _storageService.saveLocalFahrgemeinschaften(cleanedList);

      if (!_storageService.isDemoMode()) {
        try {
          await _sendPost({
            'action': 'deleteFutureMonatsabrechnungen',
            'token': token,
          });
        } catch (_) {}

        if (anyChanged) {
          for (final fg in cleanedList) {
            if (fg.id.isNotEmpty && changedIds.contains(fg.id)) {
              try {
                await _sendPost(
                  _buildFahrgemeinschaftPayload(
                    fg,
                    action: 'updateFahrgemeinschaft',
                    token: token,
                  ),
                );
              } catch (_) {}
            }
          }
        }
      }
    }

    return cleanedList;
  }

  /// Berechnet automatisch fehlende Monatsabrechnungen für alle vollständig
  /// abgeschlossenen Monate innerhalb des Gültigkeitszeitraums jeder Fahrgemeinschaft.
  Future<List<Fahrgemeinschaft>> ensureCompletedMonthsAbrechnungen({
    required List<Fahrgemeinschaft> fahrgemeinschaften,
    required List<Person> allePersonen,
    String? token,
    bool persist = true,
    DateTime? referenceDate,
  }) async {
    if (fahrgemeinschaften.isEmpty || allePersonen.isEmpty) {
      return fahrgemeinschaften;
    }

    var anyChanged = false;
    final updatedList = <Fahrgemeinschaft>[];
    final changedIds = <String>{};

    for (final fg in fahrgemeinschaften) {
      final completedMonths = fg.getAbgeschlosseneMonateImZeitraum(now: referenceDate);
      final missingMonths = completedMonths
          .where((m) => fg.getAbrechnungForMonat(m) == null)
          .toList();
      if (missingMonths.isEmpty) {
        updatedList.add(fg);
        continue;
      }

      var currentFg = fg;
      if (currentFg.mitfahrerIds.isNotEmpty && !currentFg.hatVollstaendigeRoutenInfos) {
        currentFg = await calculateOptimalRouteForFahrgemeinschaft(
          fahrgemeinschaft: currentFg,
          allePersonen: allePersonen,
          token: token,
          persist: false,
        );
      }

      final fallbackLastKm = await _resolveLetzteStreckeArbeitsplatzKm(
        fg: currentFg,
        allePersonen: allePersonen,
        token: token,
      );

      for (final m in missingMonths) {
        final abr = currentFg.calculateMonatsAbrechnung(
          monat: m,
          allePersonen: allePersonen,
          letzteStreckeFallbackKm: fallbackLastKm,
        );
        currentFg = currentFg.withUpdatedAbrechnung(abr);
      }
      currentFg = currentFg.copyWith(updatedAt: DateTime.now().toIso8601String());
      anyChanged = true;
      if (currentFg.id.isNotEmpty) {
        changedIds.add(currentFg.id);
      }
      updatedList.add(currentFg);
    }

    if (persist && anyChanged) {
      if (_storageService.isDemoMode()) {
        _demoFahrgemeinschaften
          ..clear()
          ..addAll(updatedList);
      }
      await _storageService.saveLocalFahrgemeinschaften(updatedList);
      if (!_storageService.isDemoMode()) {
        for (final fg in updatedList) {
          if (fg.id.isNotEmpty && changedIds.contains(fg.id)) {
            try {
              await _sendPost(
                _buildFahrgemeinschaftPayload(
                  fg,
                  action: 'updateFahrgemeinschaft',
                  token: token,
                  allePersonen: allePersonen,
                ),
              );
            } catch (_) {}
          }
        }
      }
    }

    return updatedList;
  }

  /// Ermittelt für eine einzelne Fahrgemeinschaft und den angegebenen Monat (Notation MM/JJJJ)
  /// die Monatsabrechnung (Gesamtvergütung des Fahrers sowie Aufteilung auf die Mitfahrenden)
  /// und legt diese bei der Fahrgemeinschaft ab.
  ///
  /// - Automatisch ([isManual] = false): nur für vollständig in der Vergangenheit liegende Monate
  ///   innerhalb des Gültigkeitszeitraums.
  /// - Manuell ([isManual] = true): auch für Monate, die ganz oder teilweise in der Zukunft liegen,
  ///   sofern der Monat innerhalb des Gültigkeitszeitraums der Fahrgemeinschaft liegt.
  Future<Fahrgemeinschaft> calculateAbrechnungForFahrgemeinschaft({
    required Fahrgemeinschaft fahrgemeinschaft,
    required List<Person> allePersonen,
    required String monat,
    String? token,
    bool persist = true,
    bool isManual = true,
    DateTime? referenceDate,
  }) async {
    final parsedMonat = Fahrgemeinschaft.parseMonatJahr(monat);
    if (parsedMonat == null) {
      throw Exception(
        'Ungültiges Monatsformat "$monat". Bitte Monat in der Notation MM/JJJJ angeben (z. B. 10/2026).',
      );
    }
    final normalizedMonat =
        Fahrgemeinschaft.formatMonatJahr(parsedMonat.monat, parsedMonat.jahr);
    final isPastCompleted = Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(
      parsedMonat.monat,
      parsedMonat.jahr,
      now: referenceDate,
    );
    final isInValidityRange = fahrgemeinschaft.isMonatInGueltigkeitszeitraum(
      parsedMonat.monat,
      parsedMonat.jahr,
    );

    if (!isManual) {
      if (!isPastCompleted || !isInValidityRange) {
        return fahrgemeinschaft;
      }
    } else {
      if (!isPastCompleted && !isInValidityRange) {
        throw Exception(
          'Monatsabrechnung für $normalizedMonat nicht möglich: Der Monat liegt ganz oder teilweise in der Zukunft und außerhalb des Gültigkeitszeitraums der Fahrgemeinschaft (${fahrgemeinschaft.zeitraumFormatted}).',
        );
      }
    }

    var currentFg = fahrgemeinschaft;
    if (currentFg.mitfahrerIds.isNotEmpty && !currentFg.hatVollstaendigeRoutenInfos) {
      currentFg = await calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: currentFg,
        allePersonen: allePersonen,
        token: token,
        persist: false,
      );
    }

    final fallbackLastKm = await _resolveLetzteStreckeArbeitsplatzKm(
      fg: currentFg,
      allePersonen: allePersonen,
      token: token,
    );

    final abrechnung = currentFg.calculateMonatsAbrechnung(
      monat: normalizedMonat,
      allePersonen: allePersonen,
      letzteStreckeFallbackKm: fallbackLastKm,
    );

    var updatedFg = currentFg.withUpdatedAbrechnung(abrechnung).copyWith(
          updatedAt: DateTime.now().toIso8601String(),
        );

    if (persist && updatedFg.id.isNotEmpty) {
      await _persistFahrgemeinschaftLocally(updatedFg);
      if (!_storageService.isDemoMode()) {
        try {
          await _sendPost(
            _buildFahrgemeinschaftPayload(
              updatedFg,
              action: 'updateFahrgemeinschaft',
              token: token,
              allePersonen: allePersonen,
            ),
          );
        } catch (_) {}
      }
    }

    return updatedFg;
  }

  /// Ermittelt automatisch bzw. auf Knopfdruck für alle Fahrgemeinschaften
  /// die Monatsabrechnung für den angegebenen Monat (Notation MM/JJJJ)
  /// und legt die Gesamtkosten und die Aufteilung auf die Mitfahrenden ab.
  ///
  /// - Automatisch ([isManual] = false): nur für vollständig abgeschlossene Monate
  ///   innerhalb des Gültigkeitszeitraums der jeweiligen Fahrgemeinschaft.
  /// - Manuell ([isManual] = true): bei Monaten, die ganz oder teilweise in der Zukunft liegen,
  ///   nur für Fahrgemeinschaften, deren Gültigkeitszeitraum diesen Monat einschließt.
  Future<List<Fahrgemeinschaft>> calculateAbrechnungForAllFahrgemeinschaften({
    required List<Fahrgemeinschaft> fahrgemeinschaften,
    required List<Person> allePersonen,
    required String monat,
    String? token,
    bool persist = true,
    bool isManual = true,
    DateTime? referenceDate,
  }) async {
    final parsedMonat = Fahrgemeinschaft.parseMonatJahr(monat);
    if (parsedMonat == null) {
      throw Exception(
        'Ungültiges Monatsformat "$monat". Bitte Monat in der Notation MM/JJJJ angeben (z. B. 10/2026).',
      );
    }
    final normalizedMonat =
        Fahrgemeinschaft.formatMonatJahr(parsedMonat.monat, parsedMonat.jahr);
    final isPastCompleted = Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(
      parsedMonat.monat,
      parsedMonat.jahr,
      now: referenceDate,
    );

    if (fahrgemeinschaften.isEmpty || allePersonen.isEmpty) {
      return fahrgemeinschaften;
    }

    if (!isManual && !isPastCompleted) {
      return fahrgemeinschaften;
    }

    var calculatedCount = 0;
    final updatedList = <Fahrgemeinschaft>[];
    final changedIds = <String>{};

    for (final fg in fahrgemeinschaften) {
      final isInValidityRange = fg.isMonatInGueltigkeitszeitraum(
        parsedMonat.monat,
        parsedMonat.jahr,
      );
      if ((!isManual && !isInValidityRange) ||
          (isManual && !isPastCompleted && !isInValidityRange)) {
        updatedList.add(fg);
        continue;
      }

      final updatedFg = await calculateAbrechnungForFahrgemeinschaft(
        fahrgemeinschaft: fg,
        allePersonen: allePersonen,
        monat: normalizedMonat,
        token: token,
        persist: false,
        isManual: isManual,
        referenceDate: referenceDate,
      );
      calculatedCount++;
      if (updatedFg.id.isNotEmpty) {
        changedIds.add(updatedFg.id);
      }
      updatedList.add(updatedFg);
    }

    if (isManual && !isPastCompleted && calculatedCount == 0) {
      throw Exception(
        'Keine Fahrgemeinschaft hat den Monat $normalizedMonat in ihrem Gültigkeitszeitraum. Zukünftige oder laufende Monate können nur innerhalb des Gültigkeitszeitraums manuell abgerechnet werden.',
      );
    }

    if (persist && calculatedCount > 0) {
      if (_storageService.isDemoMode()) {
        _demoFahrgemeinschaften
          ..clear()
          ..addAll(updatedList);
      }
      await _storageService.saveLocalFahrgemeinschaften(updatedList);
      if (!_storageService.isDemoMode()) {
        for (final fg in updatedList) {
          if (fg.id.isNotEmpty && changedIds.contains(fg.id)) {
            try {
              await _sendPost(
                _buildFahrgemeinschaftPayload(
                  fg,
                  action: 'updateFahrgemeinschaft',
                  token: token,
                  allePersonen: allePersonen,
                ),
              );
            } catch (_) {}
          }
        }
      }
    }

    return updatedList;
  }

  /// Berechnet automatisch für alle übergebenen Fahrgemeinschaften die zeitlichen Fahrstrecken
  /// (nur betroffene bzw. fehlende Zeiträume, es sei denn [forceRecalculateAll] ist true)
  /// und aktualisiert bei Änderungen automatisch die Monatsabrechnungen.
  Future<List<Fahrgemeinschaft>> calculateRoutesForAllFahrgemeinschaften({
    required List<Fahrgemeinschaft> fahrgemeinschaften,
    required List<Person> allePersonen,
    String? token,
    bool persist = true,
    bool forceRecalculateAll = false,
  }) async {
    if (fahrgemeinschaften.isEmpty || allePersonen.isEmpty) {
      return fahrgemeinschaften;
    }

    final updatedList = <Fahrgemeinschaft>[];
    for (final fg in fahrgemeinschaften) {
      final optimized = await calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: fg,
        allePersonen: allePersonen,
        token: token,
        persist: false,
        forceRecalculateAll: forceRecalculateAll,
      );
      updatedList.add(optimized);
    }

    if (persist) {
      if (_storageService.isDemoMode()) {
        _demoFahrgemeinschaften
          ..clear()
          ..addAll(updatedList);
      }
      await _storageService.saveLocalFahrgemeinschaften(updatedList);
      if (!_storageService.isDemoMode()) {
        for (final fg in updatedList) {
          if (fg.id.isNotEmpty) {
            try {
              await _sendPost(
                _buildFahrgemeinschaftPayload(
                  fg,
                  action: 'updateFahrgemeinschaft',
                  token: token,
                  allePersonen: allePersonen,
                ),
              );
            } catch (_) {}
          }
        }
      }
    }

    return updatedList;
  }

  /// Aktualisiert nach einer Adressänderung einer Person selektiv NUR die betroffenen
  /// Fahrgemeinschaften und innerhalb dieser NUR die betroffenen Fahrstreckenzeiträume
  /// sowie deren Monatsabrechnungen.
  Future<List<Fahrgemeinschaft>> recalculateAffectedFahrgemeinschaftenForPerson({
    required List<Fahrgemeinschaft> fahrgemeinschaften,
    required String personId,
    required List<Person> allePersonen,
    String? token,
    bool persist = true,
  }) async {
    if (fahrgemeinschaften.isEmpty || allePersonen.isEmpty || personId.trim().isEmpty) {
      return fahrgemeinschaften;
    }

    final updatedList = <Fahrgemeinschaft>[];
    final changedIds = <String>{};

    for (final fg in fahrgemeinschaften) {
      if (!fg.istPersonBeteiligt(personId)) {
        updatedList.add(fg);
        continue;
      }
      final optimized = await calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: fg,
        allePersonen: allePersonen,
        token: token,
        persist: false,
        forceRecalculateAll: false,
      );
      if (optimized.id.isNotEmpty) {
        changedIds.add(optimized.id);
      }
      updatedList.add(optimized);
    }

    if (persist && changedIds.isNotEmpty) {
      if (_storageService.isDemoMode()) {
        _demoFahrgemeinschaften
          ..clear()
          ..addAll(updatedList);
      }
      await _storageService.saveLocalFahrgemeinschaften(updatedList);
      if (!_storageService.isDemoMode()) {
        for (final fg in updatedList) {
          if (fg.id.isNotEmpty && changedIds.contains(fg.id)) {
            try {
              await _sendPost(
                _buildFahrgemeinschaftPayload(
                  fg,
                  action: 'updateFahrgemeinschaft',
                  token: token,
                  allePersonen: allePersonen,
                ),
              );
            } catch (_) {}
          }
        }
      }
    }

    return updatedList;
  }

  /// Erzeugt alle Kandidaten-Reihenfolgen der Mitfahrer (exakte Permutationen bis 6 Mitfahrer,
  /// darüber rotierte Startkandidaten, damit die Berechnung immer schnell bleibt).
  static List<List<Person>> _generateCandidateOrders(List<Person> mitfahrer) {
    final n = mitfahrer.length;
    if (n <= 1) return [List<Person>.from(mitfahrer)];

    if (n <= 6) {
      final results = <List<Person>>[];
      void permute(List<Person> current, List<Person> remaining) {
        if (remaining.isEmpty) {
          results.add(current);
          return;
        }
        for (int i = 0; i < remaining.length; i++) {
          final next = List<Person>.from(current)..add(remaining[i]);
          final rest = List<Person>.from(remaining)..removeAt(i);
          permute(next, rest);
        }
      }

      permute([], mitfahrer);
      return results;
    }

    // Für > 6 Mitfahrer: verschiedene Rotationen und Spiegelungen prüfen
    final results = <List<Person>>[];
    for (int i = 0; i < n; i++) {
      final rotated = <Person>[
        ...mitfahrer.sublist(i),
        ...mitfahrer.sublist(0, i),
      ];
      results.add(rotated);
      results.add(rotated.reversed.toList());
    }
    return results;
  }

  Future<void> _persistFahrgemeinschaftLocally(Fahrgemeinschaft fg) async {
    if (_storageService.isDemoMode()) {
      final dIdx = _demoFahrgemeinschaften.indexWhere((f) => f.id == fg.id);
      if (dIdx != -1) {
        _demoFahrgemeinschaften[dIdx] = fg;
      } else {
        _demoFahrgemeinschaften.insert(0, fg);
      }
      await _storageService.saveLocalFahrgemeinschaften(_demoFahrgemeinschaften);
      return;
    }

    final local = _storageService.getLocalFahrgemeinschaften();
    final idx = local.indexWhere((f) => f.id == fg.id);
    if (idx != -1) {
      local[idx] = fg;
    } else {
      local.insert(0, fg);
    }
    await _storageService.saveLocalFahrgemeinschaften(local);
  }

  /// Alle Fahrgemeinschaften abrufen (und automatisch die optimale Mitfahrer-Reihenfolge
  /// sowie Kilometer & Zeitdauer für alle Fahrgemeinschaften ermitteln).
  Future<List<Fahrgemeinschaft>> getFahrgemeinschaften(
    String? token, {
    List<Person>? allePersonen,
  }) async {
    final personsForRouting = allePersonen != null && allePersonen.isNotEmpty
        ? allePersonen
        : (_storageService.isDemoMode() ? _demoPersons : const <Person>[]);

    final needsFutureCleanup = !_storageService.hasCleanedFutureAbrechnungen();

    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 350));
      final localSaved = _storageService.getLocalFahrgemeinschaften();
      var initialList = localSaved.isNotEmpty
          ? localSaved
          : List<Fahrgemeinschaft>.from(_demoFahrgemeinschaften);

      if (needsFutureCleanup) {
        initialList = await deleteFutureMonatsabrechnungen(
          fahrgemeinschaften: initialList,
          token: token,
          persist: true,
        );
        await _storageService.setCleanedFutureAbrechnungen(true);
      }

      if (personsForRouting.isNotEmpty) {
        return calculateRoutesForAllFahrgemeinschaften(
          fahrgemeinschaften: initialList,
          allePersonen: personsForRouting,
          token: token,
          persist: true,
        );
      }
      return initialList;
    }

    try {
      final res = await _sendPost({
        'action': 'getFahrgemeinschaften',
        'token': token,
      });
      final rawList = res['fahrgemeinschaften'] as List<dynamic>? ?? [];
      var list = rawList
          .map((item) => Fahrgemeinschaft.fromJson(item as Map<String, dynamic>))
          .toList();

      if (needsFutureCleanup) {
        list = await deleteFutureMonatsabrechnungen(
          fahrgemeinschaften: list,
          token: token,
          persist: true,
        );
        await _storageService.setCleanedFutureAbrechnungen(true);
      }

      if (personsForRouting.isNotEmpty) {
        list = await calculateRoutesForAllFahrgemeinschaften(
          fahrgemeinschaften: list,
          allePersonen: personsForRouting,
          token: token,
          persist: true,
        );
      } else {
        await _storageService.saveLocalFahrgemeinschaften(list);
      }
      return list;
    } catch (_) {
      // Fallback auf lokalen Speicher, falls das Backend noch nicht aktualisiert wurde
      var local = _storageService.getLocalFahrgemeinschaften();
      if (needsFutureCleanup && local.isNotEmpty) {
        local = await deleteFutureMonatsabrechnungen(
          fahrgemeinschaften: local,
          token: token,
          persist: true,
        );
        await _storageService.setCleanedFutureAbrechnungen(true);
      }
      if (personsForRouting.isNotEmpty && local.isNotEmpty) {
        return calculateRoutesForAllFahrgemeinschaften(
          fahrgemeinschaften: local,
          allePersonen: personsForRouting,
          token: token,
          persist: true,
        );
      }
      return local;
    }
  }

  /// Neue Fahrgemeinschaft anlegen
  Future<Fahrgemeinschaft> createFahrgemeinschaft({
    required String? token,
    required AppUser currentUser,
    required String datumVon,
    required String datumBis,
    required String fahrerId,
    required List<String> teilnehmerIds,
    List<FahrgemeinschaftTeilnehmer>? teilnehmerListe,
    List<Person>? allePersonen,
  }) async {
    final now = DateTime.now().toIso8601String();
    var newFg = Fahrgemeinschaft(
      id: 'fg_${DateTime.now().millisecondsSinceEpoch}',
      createdByUserId: currentUser.id,
      createdByUserEmail: currentUser.email,
      datumVon: datumVon.trim(),
      datumBis: datumBis.trim(),
      fahrerId: fahrerId.trim(),
      teilnehmerIds: teilnehmerIds,
      teilnehmerListe: teilnehmerListe ?? const [],
      updatedAt: now,
    );

    final personsForRouting = allePersonen != null && allePersonen.isNotEmpty
        ? allePersonen
        : (_storageService.isDemoMode() ? _demoPersons : const <Person>[]);

    if (personsForRouting.isNotEmpty) {
      newFg = await calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: newFg,
        allePersonen: personsForRouting,
        token: token,
        persist: false,
      );
    }

    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 400));
      _demoFahrgemeinschaften.insert(0, newFg);
      await _storageService.saveLocalFahrgemeinschaften(_demoFahrgemeinschaften);
      return newFg;
    }

    try {
      final res = await _sendPost(
        _buildFahrgemeinschaftPayload(
          newFg,
          action: 'createFahrgemeinschaft',
          token: token,
          allePersonen: personsForRouting,
        ),
      );
      final data = res['fahrgemeinschaft'] as Map<String, dynamic>?;
      var created = data != null ? Fahrgemeinschaft.fromJson(data) : newFg;
      if (created.fahrstrecken.isEmpty && newFg.fahrstrecken.isNotEmpty) {
        created = created.copyWith(
          teilnehmerListe: newFg.teilnehmerEintraege,
          fahrstrecken: newFg.fahrstrecken,
          teilnehmerIds: newFg.teilnehmerIds,
          mitfahrerRouten: newFg.mitfahrerRouten,
          gesamtEntfernungKm: newFg.gesamtEntfernungKm,
          gesamtZeitdauerMinuten: newFg.gesamtZeitdauerMinuten,
        );
      } else if (created.mitfahrerRouten.isEmpty && newFg.mitfahrerRouten.isNotEmpty) {
        created = created.copyWith(
          teilnehmerIds: newFg.teilnehmerIds,
          mitfahrerRouten: newFg.mitfahrerRouten,
          gesamtEntfernungKm: newFg.gesamtEntfernungKm,
          gesamtZeitdauerMinuten: newFg.gesamtZeitdauerMinuten,
        );
      }
      if (created.monatsAbrechnungen.isEmpty && newFg.monatsAbrechnungen.isNotEmpty) {
        created = created.copyWith(monatsAbrechnungen: newFg.monatsAbrechnungen);
      }
      final local = _storageService.getLocalFahrgemeinschaften();
      local.insert(0, created);
      await _storageService.saveLocalFahrgemeinschaften(local);
      return created;
    } catch (_) {
      // Lokaler Fallback
      final local = _storageService.getLocalFahrgemeinschaften();
      local.insert(0, newFg);
      await _storageService.saveLocalFahrgemeinschaften(local);
      return newFg;
    }
  }

  /// Bestehende Fahrgemeinschaft aktualisieren (berechnet nur betroffene Fahrstreckenzeiträume neu
  /// und aktualisiert anschließend die Monatsabrechnungen der Fahrgemeinschaft).
  Future<Fahrgemeinschaft> updateFahrgemeinschaft({
    required String? token,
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
    final now = DateTime.now().toIso8601String();
    final existingLocal = _storageService.isDemoMode()
        ? _demoFahrgemeinschaften.where((f) => f.id == id).firstOrNull
        : _storageService.getLocalFahrgemeinschaften().where((f) => f.id == id).firstOrNull;

    var updatedFg = Fahrgemeinschaft(
      id: id,
      createdByUserId: currentUser.id,
      createdByUserEmail: currentUser.email,
      datumVon: datumVon.trim(),
      datumBis: datumBis.trim(),
      fahrerId: fahrerId.trim(),
      teilnehmerIds: teilnehmerIds,
      teilnehmerListe: teilnehmerListe ?? const [],
      fahrstrecken: existingFahrstrecken ?? existingLocal?.fahrstrecken ?? const [],
      monatsAbrechnungen: existingLocal?.monatsAbrechnungen ?? const [],
      updatedAt: now,
    );

    final personsForRouting = allePersonen != null && allePersonen.isNotEmpty
        ? allePersonen
        : (_storageService.isDemoMode() ? _demoPersons : const <Person>[]);

    if (personsForRouting.isNotEmpty) {
      updatedFg = await calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: updatedFg,
        allePersonen: personsForRouting,
        token: token,
        persist: false,
      );
    }

    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 400));
      final index = _demoFahrgemeinschaften.indexWhere((f) => f.id == id);
      if (index != -1) {
        _demoFahrgemeinschaften[index] = updatedFg;
      } else {
        _demoFahrgemeinschaften.insert(0, updatedFg);
      }
      await _storageService.saveLocalFahrgemeinschaften(_demoFahrgemeinschaften);
      return updatedFg;
    }

    try {
      final res = await _sendPost(
        _buildFahrgemeinschaftPayload(
          updatedFg,
          action: 'updateFahrgemeinschaft',
          token: token,
          allePersonen: personsForRouting,
        ),
      );
      final data = res['fahrgemeinschaft'] as Map<String, dynamic>?;
      var saved = data != null ? Fahrgemeinschaft.fromJson(data) : updatedFg;
      if (saved.fahrstrecken.isEmpty && updatedFg.fahrstrecken.isNotEmpty) {
        saved = saved.copyWith(
          teilnehmerListe: updatedFg.teilnehmerEintraege,
          fahrstrecken: updatedFg.fahrstrecken,
          teilnehmerIds: updatedFg.teilnehmerIds,
          mitfahrerRouten: updatedFg.mitfahrerRouten,
          gesamtEntfernungKm: updatedFg.gesamtEntfernungKm,
          gesamtZeitdauerMinuten: updatedFg.gesamtZeitdauerMinuten,
        );
      } else if (saved.mitfahrerRouten.isEmpty && updatedFg.mitfahrerRouten.isNotEmpty) {
        saved = saved.copyWith(
          teilnehmerIds: updatedFg.teilnehmerIds,
          mitfahrerRouten: updatedFg.mitfahrerRouten,
          gesamtEntfernungKm: updatedFg.gesamtEntfernungKm,
          gesamtZeitdauerMinuten: updatedFg.gesamtZeitdauerMinuten,
        );
      }
      if (saved.monatsAbrechnungen.isEmpty && updatedFg.monatsAbrechnungen.isNotEmpty) {
        saved = saved.copyWith(monatsAbrechnungen: updatedFg.monatsAbrechnungen);
      }
      final local = _storageService.getLocalFahrgemeinschaften();
      final idx = local.indexWhere((f) => f.id == id);
      if (idx != -1) {
        local[idx] = saved;
      } else {
        local.insert(0, saved);
      }
      await _storageService.saveLocalFahrgemeinschaften(local);
      return saved;
    } catch (_) {
      final local = _storageService.getLocalFahrgemeinschaften();
      final idx = local.indexWhere((f) => f.id == id);
      if (idx != -1) {
        local[idx] = updatedFg;
      } else {
        local.insert(0, updatedFg);
      }
      await _storageService.saveLocalFahrgemeinschaften(local);
      return updatedFg;
    }
  }

  /// Fahrgemeinschaft löschen
  Future<void> deleteFahrgemeinschaft({
    required String? token,
    required String id,
  }) async {
    if (_storageService.isDemoMode()) {
      await Future.delayed(const Duration(milliseconds: 300));
      _demoFahrgemeinschaften.removeWhere((f) => f.id == id);
      await _storageService.saveLocalFahrgemeinschaften(_demoFahrgemeinschaften);
      return;
    }

    try {
      await _sendPost({
        'action': 'deleteFahrgemeinschaft',
        'token': token,
        'id': id,
      });
    } catch (_) {}
    final local = _storageService.getLocalFahrgemeinschaften();
    local.removeWhere((f) => f.id == id);
    await _storageService.saveLocalFahrgemeinschaften(local);
  }
}
