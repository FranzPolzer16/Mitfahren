import 'dart:convert';
import 'person.dart';

/// Datensatz eines Teilnehmers einer Fahrgemeinschaft (entspricht einer Zeile im Tabellenblatt 'Teilnehmer').
/// Enthält die zeitliche Zugehörigkeit (datumVon..datumBis) und Rolle ('Fahrer' oder 'Mitfahrer').
/// Dieselbe Person kann mehrfach mit unterschiedlichen Zeiträumen und/oder Rollen eingetragen sein.
class FahrgemeinschaftTeilnehmer {
  final String id;
  final String fahrgemeinschaftId;
  final String personId;
  final String personName;
  final String rolle; // 'Fahrer' oder 'Mitfahrer'
  final String datumVon; // TT.MM.JJJJ (leer = Beginn der Fahrgemeinschaft)
  final String datumBis; // TT.MM.JJJJ (leer = Ende der Fahrgemeinschaft)
  final int reihenfolge; // Legacy/Anzeige: 0 = Fahrer, 1..n = Abhol-Position
  final String vonPersonId;
  final String vonPersonName;
  final bool vonIstFahrer;
  final String vonAdresse;
  final String nachAdresse;
  final double entfernungKm;
  final int zeitdauerMinuten;
  final int zeitdauerSekunden;
  final String? updatedAt;

  const FahrgemeinschaftTeilnehmer({
    required this.id,
    required this.fahrgemeinschaftId,
    required this.personId,
    this.personName = '',
    required this.rolle,
    this.datumVon = '',
    this.datumBis = '',
    this.reihenfolge = 0,
    this.vonPersonId = '',
    this.vonPersonName = '',
    this.vonIstFahrer = true,
    this.vonAdresse = '',
    this.nachAdresse = '',
    this.entfernungKm = 0.0,
    this.zeitdauerMinuten = 0,
    this.zeitdauerSekunden = 0,
    this.updatedAt,
  });

  bool get istFahrer => rolle.toLowerCase() == 'fahrer';

  String get datumVonFormatted => Fahrgemeinschaft.formatDateString(datumVon);
  String get datumBisFormatted => Fahrgemeinschaft.formatDateString(datumBis);

  String get zeitraumFormatted {
    final von = datumVonFormatted;
    final bis = datumBisFormatted;
    if (von.isEmpty && bis.isEmpty) return 'Gesamter Zeitraum';
    if (von.isNotEmpty && bis.isNotEmpty) return '$von – $bis';
    if (von.isNotEmpty) return 'ab $von';
    return 'bis $bis';
  }

  /// Prüft, ob dieser Teilnehmer-Eintrag an einem bestimmten Datum aktiv ist.
  bool istAktivAm(DateTime date, {DateTime? fgStart, DateTime? fgEnd}) {
    final d = DateTime(date.year, date.month, date.day);
    final rawVon = Fahrgemeinschaft.parseDate(datumVon) ?? fgStart;
    final rawBis = Fahrgemeinschaft.parseDate(datumBis) ?? fgEnd;
    final effVon = rawVon != null
        ? (fgStart != null && rawVon.isBefore(fgStart) ? fgStart : rawVon)
        : null;
    final effBis = rawBis != null
        ? (fgEnd != null && rawBis.isAfter(fgEnd) ? fgEnd : rawBis)
        : null;
    if (effVon != null && d.isBefore(effVon)) return false;
    if (effBis != null && d.isAfter(effBis)) return false;
    if (effVon != null && effBis != null && effVon.isAfter(effBis)) return false;
    return true;
  }

  factory FahrgemeinschaftTeilnehmer.fromJson(Map<String, dynamic> json) {
    final rolleRaw = (json['rolle'] ?? 'Mitfahrer').toString().trim();
    final isDriver = rolleRaw.toLowerCase() == 'fahrer';
    final pos = MitfahrerRouteInfo._parseInt(
      json['reihenfolge'] ?? (isDriver ? 0 : 1),
    );
    final fgId =
        (json['fahrgemeinschaftId'] ?? json['fahrgemeinschaftid'] ?? '').toString().trim();
    final pId = (json['personId'] ?? json['personid'] ?? json['mitfahrerId'] ?? '')
        .toString()
        .trim();
    final rawVon = (json['datumVon'] ?? json['datumvon'] ?? json['datum_von'] ?? '').toString().trim();
    final rawBis = (json['datumBis'] ?? json['datumbis'] ?? json['datum_bis'] ?? '').toString().trim();
    return FahrgemeinschaftTeilnehmer(
      id: (json['id'] ?? (fgId.isNotEmpty && pId.isNotEmpty ? '${fgId}_$pId' : '')).toString(),
      fahrgemeinschaftId: fgId,
      personId: pId,
      personName: (json['personName'] ?? json['personname'] ?? '').toString().trim(),
      rolle: isDriver ? 'Fahrer' : 'Mitfahrer',
      datumVon: Fahrgemeinschaft.formatDateString(rawVon),
      datumBis: Fahrgemeinschaft.formatDateString(rawBis),
      reihenfolge: isDriver ? 0 : (pos > 0 ? pos : 1),
      vonPersonId: (json['vonPersonId'] ?? json['vonpersonid'] ?? '').toString().trim(),
      vonPersonName: (json['vonPersonName'] ?? json['vonpersonname'] ?? '').toString().trim(),
      vonIstFahrer: MitfahrerRouteInfo._parseBool(
        json['vonIstFahrer'] ?? json['vonistfahrer'],
        defaultValue: pos <= 1,
      ),
      vonAdresse: (json['vonAdresse'] ?? json['vonadresse'] ?? '').toString().trim(),
      nachAdresse: (json['nachAdresse'] ?? json['nachadresse'] ?? '').toString().trim(),
      entfernungKm: MitfahrerRouteInfo._parseDouble(
        json['entfernungKm'] ?? json['entfernungkm'],
      ),
      zeitdauerMinuten: MitfahrerRouteInfo._parseInt(
        json['zeitdauerMinuten'] ?? json['zeitdauerminuten'],
      ),
      zeitdauerSekunden: MitfahrerRouteInfo._parseInt(
        json['zeitdauerSekunden'] ?? json['zeitdauersekunden'],
      ),
      updatedAt: (json['updatedAt'] ?? json['updatedat'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fahrgemeinschaftId': fahrgemeinschaftId,
      'personId': personId,
      'personName': personName,
      'rolle': rolle,
      'datumVon': datumVonFormatted,
      'datumBis': datumBisFormatted,
      'reihenfolge': reihenfolge,
      'vonPersonId': vonPersonId,
      'vonPersonName': vonPersonName,
      'vonIstFahrer': vonIstFahrer,
      'vonAdresse': vonAdresse,
      'nachAdresse': nachAdresse,
      'entfernungKm': entfernungKm,
      'zeitdauerMinuten': zeitdauerMinuten,
      'zeitdauerSekunden': zeitdauerSekunden,
      'updatedAt': updatedAt,
    };
  }

  FahrgemeinschaftTeilnehmer copyWith({
    String? id,
    String? fahrgemeinschaftId,
    String? personId,
    String? personName,
    String? rolle,
    String? datumVon,
    String? datumBis,
    int? reihenfolge,
    String? vonPersonId,
    String? vonPersonName,
    bool? vonIstFahrer,
    String? vonAdresse,
    String? nachAdresse,
    double? entfernungKm,
    int? zeitdauerMinuten,
    int? zeitdauerSekunden,
    String? updatedAt,
  }) {
    return FahrgemeinschaftTeilnehmer(
      id: id ?? this.id,
      fahrgemeinschaftId: fahrgemeinschaftId ?? this.fahrgemeinschaftId,
      personId: personId ?? this.personId,
      personName: personName ?? this.personName,
      rolle: rolle ?? this.rolle,
      datumVon: datumVon ?? this.datumVon,
      datumBis: datumBis ?? this.datumBis,
      reihenfolge: reihenfolge ?? this.reihenfolge,
      vonPersonId: vonPersonId ?? this.vonPersonId,
      vonPersonName: vonPersonName ?? this.vonPersonName,
      vonIstFahrer: vonIstFahrer ?? this.vonIstFahrer,
      vonAdresse: vonAdresse ?? this.vonAdresse,
      nachAdresse: nachAdresse ?? this.nachAdresse,
      entfernungKm: entfernungKm ?? this.entfernungKm,
      zeitdauerMinuten: zeitdauerMinuten ?? this.zeitdauerMinuten,
      zeitdauerSekunden: zeitdauerSekunden ?? this.zeitdauerSekunden,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Routen- und Anfahrtsinformationen für einen einzelnen Mitfahrer innerhalb einer Fahrgemeinschaft.
/// Speichert die Position in der optimalen Abhol-Reihenfolge sowie die Anzahl der Kilometer
/// und die Zeitdauer von der Adresse des Fahrers (beim 1. Mitfahrer) bzw. von der Adresse
/// des vorherigen Mitfahrers (ab dem 2. Mitfahrer) bis zu diesem Mitfahrer.
class MitfahrerRouteInfo {
  final String mitfahrerId;
  final int reihenfolge; // 1-basierte Reihenfolge beim Anfahren (1 = erster Mitfahrer, 2 = zweiter, ...)
  final String vonPersonId; // ID des Fahrers bzw. des vorherigen Mitfahrers
  final String vonPersonName; // Name des Fahrers bzw. des vorherigen Mitfahrers
  final bool vonIstFahrer; // true = Start ist Adresse des Fahrers, false = Start ist vorheriger Mitfahrer
  final String vonAdresse; // Startadresse dieser Teilstrecke (Fahrer oder vorheriger Mitfahrer)
  final String nachAdresse; // Zieladresse dieser Teilstrecke (Adresse dieses Mitfahrers)
  final double entfernungKm; // Anzahl der Kilometer dieser Teilstrecke
  final int zeitdauerMinuten; // Zeitdauer in Minuten dieser Teilstrecke
  final int zeitdauerSekunden; // Zeitdauer in Sekunden dieser Teilstrecke

  const MitfahrerRouteInfo({
    required this.mitfahrerId,
    required this.reihenfolge,
    this.vonPersonId = '',
    this.vonPersonName = '',
    this.vonIstFahrer = true,
    this.vonAdresse = '',
    this.nachAdresse = '',
    required this.entfernungKm,
    required this.zeitdauerMinuten,
    this.zeitdauerSekunden = 0,
  });

  String get entfernungFormatted {
    if (entfernungKm <= 0) return '0 km';
    if (entfernungKm == entfernungKm.roundToDouble()) {
      return '${entfernungKm.toInt()} km';
    }
    return '${entfernungKm.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  String get zeitdauerFormatted {
    final min = zeitdauerMinuten > 0
        ? zeitdauerMinuten
        : (zeitdauerSekunden > 0 ? 1 : 0);
    if (min <= 0) return '0 Min.';
    if (min >= 60) {
      final std = min ~/ 60;
      final restMin = min % 60;
      if (restMin == 0) return '$std Std.';
      return '$std Std. $restMin Min.';
    }
    return '$min Min.';
  }

  String get startpunktLabel {
    if (vonIstFahrer) {
      return vonPersonName.isNotEmpty
          ? 'Von Adresse des Fahrers ($vonPersonName)'
          : 'Von Adresse des Fahrers';
    } else {
      return vonPersonName.isNotEmpty
          ? 'Von Adresse des vorherigen Mitfahrers ($vonPersonName)'
          : 'Von Adresse des vorherigen Mitfahrers';
    }
  }

  static double _parseDouble(dynamic val) {
    if (val is double) return val;
    if (val is num) return val.toDouble();
    if (val is String) {
      return double.tryParse(val.trim().replaceAll(',', '.')) ?? 0.0;
    }
    return 0.0;
  }

  static int _parseInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.round();
    if (val is String) {
      return int.tryParse(val.trim()) ?? 0;
    }
    return 0;
  }

  static bool _parseBool(dynamic val, {bool defaultValue = true}) {
    if (val is bool) return val;
    if (val is num) return val != 0;
    if (val is String) {
      final lower = val.trim().toLowerCase();
      if (lower == 'true' || lower == '1' || lower == 'ja') return true;
      if (lower == 'false' || lower == '0' || lower == 'nein') return false;
    }
    return defaultValue;
  }

  factory MitfahrerRouteInfo.fromJson(Map<String, dynamic> json) {
    final sek = _parseInt(
      json['zeitdauerSekunden'] ?? json['zeitdauersekunden'] ?? json['durationSeconds'],
    );
    var min = _parseInt(
      json['zeitdauerMinuten'] ??
          json['zeitdauerminuten'] ??
          json['zeitdauer'] ??
          json['durationMinutes'],
    );
    if (min <= 0 && sek > 0) {
      min = (sek / 60.0).round();
      if (min < 1) min = 1;
    }
    final reihenfolge = _parseInt(json['reihenfolge'] ?? json['position'] ?? json['order']);

    return MitfahrerRouteInfo(
      mitfahrerId: (json['mitfahrerId'] ?? json['mitfahrerid'] ?? json['personId'])
              ?.toString()
              .trim() ??
          '',
      reihenfolge: reihenfolge > 0 ? reihenfolge : 1,
      vonPersonId: (json['vonPersonId'] ?? json['vonpersonid'])?.toString().trim() ?? '',
      vonPersonName: (json['vonPersonName'] ?? json['vonpersonname'])?.toString().trim() ?? '',
      vonIstFahrer: _parseBool(
        json['vonIstFahrer'] ?? json['vonistfahrer'],
        defaultValue: reihenfolge <= 1,
      ),
      vonAdresse: (json['vonAdresse'] ?? json['vonadresse'])?.toString().trim() ?? '',
      nachAdresse: (json['nachAdresse'] ?? json['nachadresse'])?.toString().trim() ?? '',
      entfernungKm: _parseDouble(
        json['entfernungKm'] ??
            json['entfernungkm'] ??
            json['kilometer'] ??
            json['anzahlKilometer'] ??
            json['distanceKm'],
      ),
      zeitdauerMinuten: min,
      zeitdauerSekunden: sek > 0 ? sek : min * 60,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'mitfahrerId': mitfahrerId,
      'reihenfolge': reihenfolge,
      'vonPersonId': vonPersonId,
      'vonPersonName': vonPersonName,
      'vonIstFahrer': vonIstFahrer,
      'vonAdresse': vonAdresse,
      'nachAdresse': nachAdresse,
      'entfernungKm': entfernungKm,
      'zeitdauerMinuten': zeitdauerMinuten,
      'zeitdauerSekunden': zeitdauerSekunden,
    };
  }

  MitfahrerRouteInfo copyWith({
    String? mitfahrerId,
    int? reihenfolge,
    String? vonPersonId,
    String? vonPersonName,
    bool? vonIstFahrer,
    String? vonAdresse,
    String? nachAdresse,
    double? entfernungKm,
    int? zeitdauerMinuten,
    int? zeitdauerSekunden,
  }) {
    return MitfahrerRouteInfo(
      mitfahrerId: mitfahrerId ?? this.mitfahrerId,
      reihenfolge: reihenfolge ?? this.reihenfolge,
      vonPersonId: vonPersonId ?? this.vonPersonId,
      vonPersonName: vonPersonName ?? this.vonPersonName,
      vonIstFahrer: vonIstFahrer ?? this.vonIstFahrer,
      vonAdresse: vonAdresse ?? this.vonAdresse,
      nachAdresse: nachAdresse ?? this.nachAdresse,
      entfernungKm: entfernungKm ?? this.entfernungKm,
      zeitdauerMinuten: zeitdauerMinuten ?? this.zeitdauerMinuten,
      zeitdauerSekunden: zeitdauerSekunden ?? this.zeitdauerSekunden,
    );
  }
}

/// Eine zeitlich abgegrenzte optimale Fahrstrecke einer Fahrgemeinschaft.
/// Im Tabellenblatt 'Fahrstrecken' (Option B) wird jede Etappe als eigene Zeile abgelegt
/// (Mitfahrer 1..n in Abhol-Reihenfolge sowie die letzte Etappe zum Arbeitsplatz).
class FahrstreckeZeitraum {
  final String id; // fahrstreckeId
  final String fahrgemeinschaftId;
  final String datumVon; // TT.MM.JJJJ
  final String datumBis; // TT.MM.JJJJ
  final String grund; // z. B. "Beginn Fahrgemeinschaft", "Beginn Mitgliedschaft: ...", "Ende Mitgliedschaft: ...", "Fahrerwechsel: ...", "Adresswechsel: ..."
  final String fahrerId;
  final String fahrerName;
  final String fahrerAdresse;
  final String zielAdresse;
  final List<MitfahrerRouteInfo> mitfahrerRouten;
  final double letzteEtappeArbeitsplatzKm;
  final int letzteEtappeArbeitsplatzMinuten;
  final int letzteEtappeArbeitsplatzSekunden;
  final double? gesamtEntfernungKm;
  final int? gesamtZeitdauerMinuten;
  final String signatur; // Deterministischer Fingerabdruck der aktiven Konstellation & Adressen
  final String? berechnetAm;
  final String? updatedAt;

  const FahrstreckeZeitraum({
    required this.id,
    required this.fahrgemeinschaftId,
    required this.datumVon,
    required this.datumBis,
    this.grund = '',
    required this.fahrerId,
    this.fahrerName = '',
    this.fahrerAdresse = '',
    this.zielAdresse = '',
    this.mitfahrerRouten = const [],
    this.letzteEtappeArbeitsplatzKm = 0.0,
    this.letzteEtappeArbeitsplatzMinuten = 0,
    this.letzteEtappeArbeitsplatzSekunden = 0,
    this.gesamtEntfernungKm,
    this.gesamtZeitdauerMinuten,
    this.signatur = '',
    this.berechnetAm,
    this.updatedAt,
  });

  List<String> get mitfahrerIds =>
      mitfahrerRouten.map((r) => r.mitfahrerId).toList(growable: false);

  String get datumVonFormatted => Fahrgemeinschaft.formatDateString(datumVon);
  String get datumBisFormatted => Fahrgemeinschaft.formatDateString(datumBis);

  String get zeitraumFormatted {
    final von = datumVonFormatted;
    final bis = datumBisFormatted;
    if (von.isEmpty && bis.isEmpty) return 'Kein Zeitraum';
    if (von.isNotEmpty && bis.isNotEmpty) return '$von – $bis';
    return von.isNotEmpty ? 'ab $von' : 'bis $bis';
  }

  String get gesamtEntfernungFormatted {
    final km = gesamtEntfernungKm;
    if (km == null || km <= 0) return '';
    if (km == km.roundToDouble()) return '${km.toInt()} km';
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  String get gesamtZeitdauerFormatted {
    final min = gesamtZeitdauerMinuten;
    if (min == null || min <= 0) return '';
    if (min >= 60) {
      final std = min ~/ 60;
      final rest = min % 60;
      return rest == 0 ? '$std Std.' : '$std Std. $rest Min.';
    }
    return '$min Min.';
  }

  bool get istBerechnet =>
      (berechnetAm != null && berechnetAm!.trim().isNotEmpty) ||
      mitfahrerRouten.any((r) => r.entfernungKm > 0 || r.zeitdauerMinuten > 0);

  bool istGueltigAm(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    final von = Fahrgemeinschaft.parseDate(datumVon);
    final bis = Fahrgemeinschaft.parseDate(datumBis);
    if (von != null && d.isBefore(von)) return false;
    if (bis != null && d.isAfter(bis)) return false;
    return true;
  }

  bool ueberschneidetZeitraum(DateTime start, DateTime end) {
    final von = Fahrgemeinschaft.parseDate(datumVon);
    final bis = Fahrgemeinschaft.parseDate(datumBis);
    if (von != null && end.isBefore(von)) return false;
    if (bis != null && start.isAfter(bis)) return false;
    return true;
  }

  MitfahrerRouteInfo? getRouteInfoForMitfahrer(String personId) {
    for (final r in mitfahrerRouten) {
      if (r.mitfahrerId == personId) return r;
    }
    return null;
  }

  /// Erzeugt die einzelnen Tabellenblatt-Zeilen im Option-B-Format (1 Zeile pro Etappe)
  /// für das Google-Sheets-Tabellenblatt 'Fahrstrecken'.
  List<Map<String, dynamic>> toSheetRows({List<Person> allePersonen = const []}) {
    String resolveName(String pid, String fallback) {
      if (fallback.trim().isNotEmpty) return fallback.trim();
      for (final p in allePersonen) {
        if (p.id == pid) return p.fullName;
      }
      return '';
    }

    final rows = <Map<String, dynamic>>[];
    final fName = resolveName(fahrerId, fahrerName);

    if (mitfahrerRouten.isEmpty) {
      rows.add({
        'id': '${id}_0',
        'fahrstreckeId': id,
        'fahrgemeinschaftId': fahrgemeinschaftId,
        'datumVon': datumVonFormatted,
        'datumBis': datumBisFormatted,
        'grund': grund,
        'fahrerId': fahrerId,
        'fahrerName': fName,
        'reihenfolge': 0,
        'personId': fahrerId,
        'personName': fName,
        'vonPersonId': fahrerId,
        'vonPersonName': fName,
        'vonIstFahrer': true,
        'vonAdresse': fahrerAdresse,
        'nachAdresse': zielAdresse,
        'nachIstArbeitsplatz': true,
        'entfernungKm': gesamtEntfernungKm ?? 0.0,
        'zeitdauerMinuten': gesamtZeitdauerMinuten ?? 0,
        'zeitdauerSekunden': (gesamtZeitdauerMinuten ?? 0) * 60,
        'gesamtEntfernungKm': gesamtEntfernungKm ?? 0.0,
        'gesamtZeitdauerMinuten': gesamtZeitdauerMinuten ?? 0,
        'signatur': signatur,
        'berechnetAm': berechnetAm ?? '',
        'updatedAt': updatedAt ?? '',
      });
      return rows;
    }

    final sorted = List<MitfahrerRouteInfo>.from(mitfahrerRouten)
      ..sort((a, b) => a.reihenfolge.compareTo(b.reihenfolge));

    for (int i = 0; i < sorted.length; i++) {
      final r = sorted[i];
      final mName = resolveName(r.mitfahrerId, '');
      rows.add({
        'id': '${id}_${i + 1}',
        'fahrstreckeId': id,
        'fahrgemeinschaftId': fahrgemeinschaftId,
        'datumVon': datumVonFormatted,
        'datumBis': datumBisFormatted,
        'grund': grund,
        'fahrerId': fahrerId,
        'fahrerName': fName,
        'reihenfolge': i + 1,
        'personId': r.mitfahrerId,
        'personName': mName,
        'vonPersonId': r.vonPersonId,
        'vonPersonName': r.vonPersonName.isNotEmpty
            ? r.vonPersonName
            : resolveName(r.vonPersonId, ''),
        'vonIstFahrer': r.vonIstFahrer,
        'vonAdresse': r.vonAdresse,
        'nachAdresse': r.nachAdresse,
        'nachIstArbeitsplatz': false,
        'entfernungKm': r.entfernungKm,
        'zeitdauerMinuten': r.zeitdauerMinuten,
        'zeitdauerSekunden': r.zeitdauerSekunden,
        'gesamtEntfernungKm': gesamtEntfernungKm ?? 0.0,
        'gesamtZeitdauerMinuten': gesamtZeitdauerMinuten ?? 0,
        'signatur': signatur,
        'berechnetAm': berechnetAm ?? '',
        'updatedAt': updatedAt ?? '',
      });
    }

    // Abschließende Etappe vom letzten Mitfahrer zum Arbeitsplatz
    final lastLeg = sorted.last;
    final lastName = resolveName(lastLeg.mitfahrerId, '');
    rows.add({
      'id': '${id}_${sorted.length + 1}',
      'fahrstreckeId': id,
      'fahrgemeinschaftId': fahrgemeinschaftId,
      'datumVon': datumVonFormatted,
      'datumBis': datumBisFormatted,
      'grund': grund,
      'fahrerId': fahrerId,
      'fahrerName': fName,
      'reihenfolge': sorted.length + 1,
      'personId': '',
      'personName': 'Arbeitsplatz',
      'vonPersonId': lastLeg.mitfahrerId,
      'vonPersonName': lastName,
      'vonIstFahrer': false,
      'vonAdresse': lastLeg.nachAdresse,
      'nachAdresse': zielAdresse,
      'nachIstArbeitsplatz': true,
      'entfernungKm': letzteEtappeArbeitsplatzKm,
      'zeitdauerMinuten': letzteEtappeArbeitsplatzMinuten,
      'zeitdauerSekunden': letzteEtappeArbeitsplatzSekunden,
      'gesamtEntfernungKm': gesamtEntfernungKm ?? 0.0,
      'gesamtZeitdauerMinuten': gesamtZeitdauerMinuten ?? 0,
      'signatur': signatur,
      'berechnetAm': berechnetAm ?? '',
      'updatedAt': updatedAt ?? '',
    });

    return rows;
  }

  /// Rekonstruiert aus flachen Option-B-Tabellenblatt-Zeilen ('Fahrstrecken')
  /// die gruppierten [FahrstreckeZeitraum]-Objekte.
  static List<FahrstreckeZeitraum> fromSheetRows(List<Map<String, dynamic>> rows) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final fsId = (row['fahrstreckeId'] ?? row['fahrstreckeid'] ?? '').toString().trim();
      if (fsId.isEmpty) continue;
      grouped.putIfAbsent(fsId, () => []).add(row);
    }

    final result = <FahrstreckeZeitraum>[];
    for (final entry in grouped.entries) {
      final groupRows = List<Map<String, dynamic>>.from(entry.value)
        ..sort((a, b) => MitfahrerRouteInfo._parseInt(a['reihenfolge'])
            .compareTo(MitfahrerRouteInfo._parseInt(b['reihenfolge'])));
      final first = groupRows.first;
      final routen = <MitfahrerRouteInfo>[];
      double lastKm = 0.0;
      int lastMin = 0;
      int lastSek = 0;
      String fahrerAdresse = '';
      String zielAdresse = '';

      for (final r in groupRows) {
        final isArb = MitfahrerRouteInfo._parseBool(
          r['nachIstArbeitsplatz'] ?? r['nachistarbeitsplatz'],
          defaultValue: false,
        );
        final pos = MitfahrerRouteInfo._parseInt(r['reihenfolge']);
        if (pos == 0) {
          fahrerAdresse = (r['vonAdresse'] ?? r['vonadresse'] ?? '').toString().trim();
          zielAdresse = (r['nachAdresse'] ?? r['nachadresse'] ?? '').toString().trim();
          continue;
        }
        if (isArb) {
          lastKm = MitfahrerRouteInfo._parseDouble(r['entfernungKm'] ?? r['entfernungkm']);
          lastMin = MitfahrerRouteInfo._parseInt(r['zeitdauerMinuten'] ?? r['zeitdauerminuten']);
          lastSek = MitfahrerRouteInfo._parseInt(r['zeitdauerSekunden'] ?? r['zeitdauersekunden']);
          zielAdresse = (r['nachAdresse'] ?? r['nachadresse'] ?? '').toString().trim();
        } else {
          final info = MitfahrerRouteInfo.fromJson(r);
          if (info.mitfahrerId.isNotEmpty) {
            routen.add(info);
            if (info.vonIstFahrer && info.vonAdresse.isNotEmpty) {
              fahrerAdresse = info.vonAdresse;
            }
          }
        }
      }

      result.add(
        FahrstreckeZeitraum(
          id: entry.key,
          fahrgemeinschaftId:
              (first['fahrgemeinschaftId'] ?? first['fahrgemeinschaftid'] ?? '').toString().trim(),
          datumVon: Fahrgemeinschaft.formatDateString(
            (first['datumVon'] ?? first['datumvon'] ?? '').toString(),
          ),
          datumBis: Fahrgemeinschaft.formatDateString(
            (first['datumBis'] ?? first['datumbis'] ?? '').toString(),
          ),
          grund: (first['grund'] ?? '').toString().trim(),
          fahrerId: (first['fahrerId'] ?? first['fahrerid'] ?? '').toString().trim(),
          fahrerName: (first['fahrerName'] ?? first['fahrername'] ?? '').toString().trim(),
          fahrerAdresse: fahrerAdresse,
          zielAdresse: zielAdresse,
          mitfahrerRouten: routen,
          letzteEtappeArbeitsplatzKm: lastKm,
          letzteEtappeArbeitsplatzMinuten: lastMin,
          letzteEtappeArbeitsplatzSekunden: lastSek,
          gesamtEntfernungKm: Fahrgemeinschaft._parseNullableDouble(
            first['gesamtEntfernungKm'] ?? first['gesamtentfernungkm'],
          ),
          gesamtZeitdauerMinuten: Fahrgemeinschaft._parseNullableInt(
            first['gesamtZeitdauerMinuten'] ?? first['gesamtzeitdauerminuten'],
          ),
          signatur: (first['signatur'] ?? '').toString().trim(),
          berechnetAm: (first['berechnetAm'] ?? first['berechnetam'])?.toString(),
          updatedAt: (first['updatedAt'] ?? first['updatedat'])?.toString(),
        ),
      );
    }

    result.sort((a, b) {
      final da = Fahrgemeinschaft.parseDate(a.datumVon);
      final db = Fahrgemeinschaft.parseDate(b.datumVon);
      if (da == null && db == null) return 0;
      if (da == null) return -1;
      if (db == null) return 1;
      return da.compareTo(db);
    });
    return result;
  }

  factory FahrstreckeZeitraum.fromJson(Map<String, dynamic> json) {
    final rawRouten = json['mitfahrerRouten'] ?? json['mitfahrerrouten'];
    final routen = Fahrgemeinschaft._parseRoutenList(rawRouten);
    return FahrstreckeZeitraum(
      id: (json['id'] ?? json['fahrstreckeId'] ?? json['fahrstreckeid'] ?? '').toString().trim(),
      fahrgemeinschaftId:
          (json['fahrgemeinschaftId'] ?? json['fahrgemeinschaftid'] ?? '').toString().trim(),
      datumVon: Fahrgemeinschaft.formatDateString(
        (json['datumVon'] ?? json['datumvon'] ?? '').toString(),
      ),
      datumBis: Fahrgemeinschaft.formatDateString(
        (json['datumBis'] ?? json['datumbis'] ?? '').toString(),
      ),
      grund: (json['grund'] ?? '').toString().trim(),
      fahrerId: (json['fahrerId'] ?? json['fahrerid'] ?? '').toString().trim(),
      fahrerName: (json['fahrerName'] ?? json['fahrername'] ?? '').toString().trim(),
      fahrerAdresse: (json['fahrerAdresse'] ?? json['fahreradresse'] ?? '').toString().trim(),
      zielAdresse: (json['zielAdresse'] ?? json['zieladresse'] ?? '').toString().trim(),
      mitfahrerRouten: routen,
      letzteEtappeArbeitsplatzKm: MitfahrerRouteInfo._parseDouble(
        json['letzteEtappeArbeitsplatzKm'] ?? json['letzteetappearbeitsplatzkm'] ?? 0.0,
      ),
      letzteEtappeArbeitsplatzMinuten: MitfahrerRouteInfo._parseInt(
        json['letzteEtappeArbeitsplatzMinuten'] ?? json['letzteetappearbeitsplatzminuten'] ?? 0,
      ),
      letzteEtappeArbeitsplatzSekunden: MitfahrerRouteInfo._parseInt(
        json['letzteEtappeArbeitsplatzSekunden'] ?? json['letzteetappearbeitsplatzsekunden'] ?? 0,
      ),
      gesamtEntfernungKm: Fahrgemeinschaft._parseNullableDouble(
        json['gesamtEntfernungKm'] ?? json['gesamtentfernungkm'],
      ),
      gesamtZeitdauerMinuten: Fahrgemeinschaft._parseNullableInt(
        json['gesamtZeitdauerMinuten'] ?? json['gesamtzeitdauerminuten'],
      ),
      signatur: (json['signatur'] ?? '').toString().trim(),
      berechnetAm: (json['berechnetAm'] ?? json['berechnetam'])?.toString(),
      updatedAt: (json['updatedAt'] ?? json['updatedat'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fahrgemeinschaftId': fahrgemeinschaftId,
      'datumVon': datumVonFormatted,
      'datumBis': datumBisFormatted,
      'grund': grund,
      'fahrerId': fahrerId,
      'fahrerName': fahrerName,
      'fahrerAdresse': fahrerAdresse,
      'zielAdresse': zielAdresse,
      'mitfahrerRouten': mitfahrerRouten.map((r) => r.toJson()).toList(),
      'letzteEtappeArbeitsplatzKm': letzteEtappeArbeitsplatzKm,
      'letzteEtappeArbeitsplatzMinuten': letzteEtappeArbeitsplatzMinuten,
      'letzteEtappeArbeitsplatzSekunden': letzteEtappeArbeitsplatzSekunden,
      'gesamtEntfernungKm': gesamtEntfernungKm,
      'gesamtZeitdauerMinuten': gesamtZeitdauerMinuten,
      'signatur': signatur,
      'berechnetAm': berechnetAm,
      'updatedAt': updatedAt,
    };
  }

  FahrstreckeZeitraum copyWith({
    String? id,
    String? fahrgemeinschaftId,
    String? datumVon,
    String? datumBis,
    String? grund,
    String? fahrerId,
    String? fahrerName,
    String? fahrerAdresse,
    String? zielAdresse,
    List<MitfahrerRouteInfo>? mitfahrerRouten,
    double? letzteEtappeArbeitsplatzKm,
    int? letzteEtappeArbeitsplatzMinuten,
    int? letzteEtappeArbeitsplatzSekunden,
    double? gesamtEntfernungKm,
    int? gesamtZeitdauerMinuten,
    String? signatur,
    String? berechnetAm,
    String? updatedAt,
  }) {
    return FahrstreckeZeitraum(
      id: id ?? this.id,
      fahrgemeinschaftId: fahrgemeinschaftId ?? this.fahrgemeinschaftId,
      datumVon: datumVon ?? this.datumVon,
      datumBis: datumBis ?? this.datumBis,
      grund: grund ?? this.grund,
      fahrerId: fahrerId ?? this.fahrerId,
      fahrerName: fahrerName ?? this.fahrerName,
      fahrerAdresse: fahrerAdresse ?? this.fahrerAdresse,
      zielAdresse: zielAdresse ?? this.zielAdresse,
      mitfahrerRouten: mitfahrerRouten ?? this.mitfahrerRouten,
      letzteEtappeArbeitsplatzKm: letzteEtappeArbeitsplatzKm ?? this.letzteEtappeArbeitsplatzKm,
      letzteEtappeArbeitsplatzMinuten:
          letzteEtappeArbeitsplatzMinuten ?? this.letzteEtappeArbeitsplatzMinuten,
      letzteEtappeArbeitsplatzSekunden:
          letzteEtappeArbeitsplatzSekunden ?? this.letzteEtappeArbeitsplatzSekunden,
      gesamtEntfernungKm: gesamtEntfernungKm ?? this.gesamtEntfernungKm,
      gesamtZeitdauerMinuten: gesamtZeitdauerMinuten ?? this.gesamtZeitdauerMinuten,
      signatur: signatur ?? this.signatur,
      berechnetAm: berechnetAm ?? this.berechnetAm,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Einzelner geplanter Fahrstrecken-Zeitraum aus der automatischen Zeitscheiben-Berechnung.
class FahrstreckePlanEintrag {
  final FahrstreckeZeitraum strecke;
  final List<String> activeMitfahrerIds;
  final bool needsRouteCalculation;
  final bool isUnchanged;

  const FahrstreckePlanEintrag({
    required this.strecke,
    required this.activeMitfahrerIds,
    required this.needsRouteCalculation,
    required this.isUnchanged,
  });
}

/// Gesamtergebnis der automatischen Zeitscheiben-Ableitung für eine Fahrgemeinschaft.
class FahrstreckenPlanErgebnis {
  final List<FahrstreckePlanEintrag> eintraege;
  final bool hasChanges;

  const FahrstreckenPlanErgebnis({
    required this.eintraege,
    required this.hasChanges,
  });

  List<FahrstreckeZeitraum> get strecken =>
      eintraege.map((e) => e.strecke).toList(growable: false);

  bool get anyNeedsRouteCalculation =>
      eintraege.any((e) => e.needsRouteCalculation);
}

/// Vergütungs-Zusammenfassung für einen Fahrer innerhalb einer Monatsabrechnung
/// (relevant insbesondere bei Fahrerwechsel innerhalb eines Monats).
class FahrerAbrechnungInfo {
  final String fahrerId;
  final String fahrerName;
  final int anzahlFahrttage;
  final double kostenProKm;
  final double gesamtVerguetungMonat;

  const FahrerAbrechnungInfo({
    required this.fahrerId,
    required this.fahrerName,
    required this.anzahlFahrttage,
    required this.kostenProKm,
    required this.gesamtVerguetungMonat,
  });

  String get gesamtVerguetungMonatFormatted =>
      '${gesamtVerguetungMonat.toStringAsFixed(2).replaceAll('.', ',')} €';

  String get kostenProKmFormatted =>
      '${kostenProKm.toStringAsFixed(2).replaceAll('.', ',')} €/km';

  factory FahrerAbrechnungInfo.fromJson(Map<String, dynamic> json) {
    return FahrerAbrechnungInfo(
      fahrerId: (json['fahrerId'] ?? json['fahrerid'])?.toString() ?? '',
      fahrerName: (json['fahrerName'] ?? json['fahrername'])?.toString() ?? '',
      anzahlFahrttage: MitfahrerRouteInfo._parseInt(
        json['anzahlFahrttage'] ?? json['anzahlfahrttage'] ?? 0,
      ),
      kostenProKm: MitfahrerRouteInfo._parseDouble(
        json['kostenProKm'] ?? json['kostenprokm'] ?? 0.0,
      ),
      gesamtVerguetungMonat: MitfahrerRouteInfo._parseDouble(
        json['gesamtVerguetungMonat'] ?? json['gesamtverguetungmonat'] ?? 0.0,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fahrerId': fahrerId,
      'fahrerName': fahrerName,
      'anzahlFahrttage': anzahlFahrttage,
      'kostenProKm': kostenProKm,
      'gesamtVerguetungMonat': gesamtVerguetungMonat,
    };
  }
}

/// Abrechnungs-Teilzeitraum innerhalb einer Monatsabrechnung (entspricht der Schnittmenge
/// des Monats mit einem zeitlichen Fahrstrecken-Zeitraum).
class TeilzeitraumAbrechnung {
  final String fahrstreckeId;
  final String zeitraumVon;
  final String zeitraumBis;
  final String grund;
  final int anzahlFahrttage;
  final int anzahlFeiertageWerktags;
  final List<String> feiertageListe;
  final String fahrerId;
  final String fahrerName;
  final double kostenProKm;
  final double verguetungsStreckeKmEinfach;
  final double verguetungsStreckeKmHinUndRueckTag;
  final double verguetungFahrerProTag;
  final double gesamtKosten;
  final List<MitfahrerAbrechnungInfo> mitfahrerAufteilung;
  final List<AbrechnungsStreckeInfo> streckenDetails;

  const TeilzeitraumAbrechnung({
    this.fahrstreckeId = '',
    required this.zeitraumVon,
    required this.zeitraumBis,
    this.grund = '',
    required this.anzahlFahrttage,
    this.anzahlFeiertageWerktags = 0,
    this.feiertageListe = const [],
    required this.fahrerId,
    required this.fahrerName,
    required this.kostenProKm,
    required this.verguetungsStreckeKmEinfach,
    required this.verguetungsStreckeKmHinUndRueckTag,
    required this.verguetungFahrerProTag,
    required this.gesamtKosten,
    this.mitfahrerAufteilung = const [],
    this.streckenDetails = const [],
  });

  String get gesamtKostenFormatted =>
      '${gesamtKosten.toStringAsFixed(2).replaceAll('.', ',')} €';

  String get verguetungFahrerProTagFormatted =>
      '${verguetungFahrerProTag.toStringAsFixed(2).replaceAll('.', ',')} €';

  factory TeilzeitraumAbrechnung.fromJson(Map<String, dynamic> json) {
    final rawAufteilung = json['mitfahrerAufteilung'] ?? json['mitfahreraufteilung'];
    final rawStrecken = json['streckenDetails'] ?? json['streckendetails'];
    final rawFeiertage = json['feiertageListe'] ?? json['feiertageliste'];
    return TeilzeitraumAbrechnung(
      fahrstreckeId: (json['fahrstreckeId'] ?? json['fahrstreckeid'] ?? '').toString().trim(),
      zeitraumVon: Fahrgemeinschaft.formatDateString(
        (json['zeitraumVon'] ?? json['zeitraumvon'] ?? '').toString(),
      ),
      zeitraumBis: Fahrgemeinschaft.formatDateString(
        (json['zeitraumBis'] ?? json['zeitraumbis'] ?? '').toString(),
      ),
      grund: (json['grund'] ?? '').toString().trim(),
      anzahlFahrttage: MitfahrerRouteInfo._parseInt(
        json['anzahlFahrttage'] ?? json['anzahlfahrttage'] ?? 0,
      ),
      anzahlFeiertageWerktags: MitfahrerRouteInfo._parseInt(
        json['anzahlFeiertageWerktags'] ?? json['anzahlfeiertagewerktags'] ?? 0,
      ),
      feiertageListe: Fahrgemeinschaft._parseStringList(rawFeiertage),
      fahrerId: (json['fahrerId'] ?? json['fahrerid'] ?? '').toString(),
      fahrerName: (json['fahrerName'] ?? json['fahrername'] ?? '').toString(),
      kostenProKm: MitfahrerRouteInfo._parseDouble(json['kostenProKm'] ?? json['kostenprokm']),
      verguetungsStreckeKmEinfach: MitfahrerRouteInfo._parseDouble(
        json['verguetungsStreckeKmEinfach'] ?? json['verguetungsstreckekmeinfach'],
      ),
      verguetungsStreckeKmHinUndRueckTag: MitfahrerRouteInfo._parseDouble(
        json['verguetungsStreckeKmHinUndRueckTag'] ?? json['verguetungsstreckekmhinundruecktag'],
      ),
      verguetungFahrerProTag: MitfahrerRouteInfo._parseDouble(
        json['verguetungFahrerProTag'] ?? json['verguetungfahrerprotag'],
      ),
      gesamtKosten: MitfahrerRouteInfo._parseDouble(
        json['gesamtKosten'] ?? json['gesamtkosten'],
      ),
      mitfahrerAufteilung: rawAufteilung is List
          ? rawAufteilung
              .whereType<Map>()
              .map((m) => MitfahrerAbrechnungInfo.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      streckenDetails: rawStrecken is List
          ? rawStrecken
              .whereType<Map>()
              .map((m) => AbrechnungsStreckeInfo.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fahrstreckeId': fahrstreckeId,
      'zeitraumVon': zeitraumVon,
      'zeitraumBis': zeitraumBis,
      'grund': grund,
      'anzahlFahrttage': anzahlFahrttage,
      'anzahlFeiertageWerktags': anzahlFeiertageWerktags,
      'feiertageListe': feiertageListe,
      'fahrerId': fahrerId,
      'fahrerName': fahrerName,
      'kostenProKm': kostenProKm,
      'verguetungsStreckeKmEinfach': verguetungsStreckeKmEinfach,
      'verguetungsStreckeKmHinUndRueckTag': verguetungsStreckeKmHinUndRueckTag,
      'verguetungFahrerProTag': verguetungFahrerProTag,
      'gesamtKosten': gesamtKosten,
      'mitfahrerAufteilung': mitfahrerAufteilung.map((m) => m.toJson()).toList(),
      'streckenDetails': streckenDetails.map((s) => s.toJson()).toList(),
    };
  }
}

/// Informationen zu einer abgerechneten Teilstrecke ab dem 1. Mitfahrer
/// (Strecke zum nächsten Mitfahrer bzw. vom letzten Mitfahrer zum Arbeitsplatz).
class AbrechnungsStreckeInfo {
  final int streckeNr; // 1-basiert (1 = ab 1. Mitfahrer, 2 = ab 2. Mitfahrer, ...)
  final String zeitraumVon; // Optional: Teilzeitraum innerhalb des Monats
  final String zeitraumBis;
  final int anzahlFahrttage;
  final String fahrerName;
  final String vonPersonId;
  final String vonPersonName;
  final String vonAdresse;
  final String nachPersonId; // leer, wenn Ziel = Arbeitsplatz
  final String nachLabel; // Name des nächsten Mitfahrers oder 'Arbeitsplatz'
  final String nachAdresse;
  final bool nachIstArbeitsplatz;
  final double entfernungKm; // Einfache Strecke in km
  final double kostenProKm; // Kosten pro KM des Fahrers in €
  final int anzahlMitfahrende; // Anzahl der auf dieser Strecke Mitfahrenden
  final List<String> mitfahrendeIds; // IDs der auf dieser Strecke Mitfahrenden
  final List<String> mitfahrendeNamen; // Namen der auf dieser Strecke Mitfahrenden
  final double verguetungFahrerEinfach; // kostenProKm * entfernungKm
  final double verguetungFahrerHinUndRueckTag; // 2 * kostenProKm * entfernungKm
  final double verguetungFahrerMonat; // verguetungFahrerHinUndRueckTag * anzahlFahrttage
  final double kostenProMitfahrerEinfach; // kostenProKm * entfernungKm / anzahlMitfahrende
  final double kostenProMitfahrerHinUndRueckTag; // 2 * kostenProKm * entfernungKm / anzahlMitfahrende
  final double kostenProMitfahrerMonat; // kostenProMitfahrerHinUndRueckTag * anzahlFahrttage

  const AbrechnungsStreckeInfo({
    required this.streckeNr,
    this.zeitraumVon = '',
    this.zeitraumBis = '',
    this.anzahlFahrttage = 0,
    this.fahrerName = '',
    required this.vonPersonId,
    required this.vonPersonName,
    this.vonAdresse = '',
    this.nachPersonId = '',
    required this.nachLabel,
    this.nachAdresse = '',
    this.nachIstArbeitsplatz = false,
    required this.entfernungKm,
    required this.kostenProKm,
    required this.anzahlMitfahrende,
    this.mitfahrendeIds = const [],
    this.mitfahrendeNamen = const [],
    required this.verguetungFahrerEinfach,
    required this.verguetungFahrerHinUndRueckTag,
    required this.verguetungFahrerMonat,
    required this.kostenProMitfahrerEinfach,
    required this.kostenProMitfahrerHinUndRueckTag,
    required this.kostenProMitfahrerMonat,
  });

  String get entfernungFormatted {
    if (entfernungKm <= 0) return '0 km';
    if (entfernungKm == entfernungKm.roundToDouble()) {
      return '${entfernungKm.toInt()} km';
    }
    return '${entfernungKm.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  String get verguetungFahrerTagFormatted =>
      '${verguetungFahrerHinUndRueckTag.toStringAsFixed(2).replaceAll('.', ',')} €';

  String get verguetungFahrerMonatFormatted =>
      '${verguetungFahrerMonat.toStringAsFixed(2).replaceAll('.', ',')} €';

  String get kostenProMitfahrerTagFormatted =>
      '${kostenProMitfahrerHinUndRueckTag.toStringAsFixed(2).replaceAll('.', ',')} €';

  String get kostenProMitfahrerMonatFormatted =>
      '${kostenProMitfahrerMonat.toStringAsFixed(2).replaceAll('.', ',')} €';

  factory AbrechnungsStreckeInfo.fromJson(Map<String, dynamic> json) {
    final mitfahrendeRaw = json['mitfahrendeIds'] ?? json['mitfahrendeids'];
    final namenRaw = json['mitfahrendeNamen'] ?? json['mitfahrendenamen'];
    return AbrechnungsStreckeInfo(
      streckeNr: MitfahrerRouteInfo._parseInt(json['streckeNr'] ?? json['streckenr'] ?? 1),
      zeitraumVon: Fahrgemeinschaft.formatDateString(
        (json['zeitraumVon'] ?? json['zeitraumvon'] ?? '').toString(),
      ),
      zeitraumBis: Fahrgemeinschaft.formatDateString(
        (json['zeitraumBis'] ?? json['zeitraumbis'] ?? '').toString(),
      ),
      anzahlFahrttage: MitfahrerRouteInfo._parseInt(
        json['anzahlFahrttage'] ?? json['anzahlfahrttage'] ?? 0,
      ),
      fahrerName: (json['fahrerName'] ?? json['fahrername'] ?? '').toString(),
      vonPersonId: (json['vonPersonId'] ?? json['vonpersonid'])?.toString() ?? '',
      vonPersonName: (json['vonPersonName'] ?? json['vonpersonname'])?.toString() ?? '',
      vonAdresse: (json['vonAdresse'] ?? json['vonadresse'])?.toString() ?? '',
      nachPersonId: (json['nachPersonId'] ?? json['nachpersonid'])?.toString() ?? '',
      nachLabel: (json['nachLabel'] ?? json['nachlabel'])?.toString() ?? '',
      nachAdresse: (json['nachAdresse'] ?? json['nachadresse'])?.toString() ?? '',
      nachIstArbeitsplatz: MitfahrerRouteInfo._parseBool(
        json['nachIstArbeitsplatz'] ?? json['nachistarbeitsplatz'],
        defaultValue: false,
      ),
      entfernungKm: MitfahrerRouteInfo._parseDouble(json['entfernungKm'] ?? json['entfernungkm']),
      kostenProKm: MitfahrerRouteInfo._parseDouble(json['kostenProKm'] ?? json['kostenprokm']),
      anzahlMitfahrende: MitfahrerRouteInfo._parseInt(
        json['anzahlMitfahrende'] ?? json['anzahlmitfahrende'] ?? 1,
      ),
      mitfahrendeIds: Fahrgemeinschaft._parseStringList(mitfahrendeRaw),
      mitfahrendeNamen: Fahrgemeinschaft._parseStringList(namenRaw),
      verguetungFahrerEinfach: MitfahrerRouteInfo._parseDouble(
        json['verguetungFahrerEinfach'] ?? json['verguetungfahrereinfach'],
      ),
      verguetungFahrerHinUndRueckTag: MitfahrerRouteInfo._parseDouble(
        json['verguetungFahrerHinUndRueckTag'] ?? json['verguetungfahrerhinundruecktag'],
      ),
      verguetungFahrerMonat: MitfahrerRouteInfo._parseDouble(
        json['verguetungFahrerMonat'] ?? json['verguetungfahrermonat'],
      ),
      kostenProMitfahrerEinfach: MitfahrerRouteInfo._parseDouble(
        json['kostenProMitfahrerEinfach'] ?? json['kostenpromitfahrereinfach'],
      ),
      kostenProMitfahrerHinUndRueckTag: MitfahrerRouteInfo._parseDouble(
        json['kostenProMitfahrerHinUndRueckTag'] ?? json['kostenpromitfahrerhinundruecktag'],
      ),
      kostenProMitfahrerMonat: MitfahrerRouteInfo._parseDouble(
        json['kostenProMitfahrerMonat'] ?? json['kostenpromitfahrermonat'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'streckeNr': streckeNr,
      'zeitraumVon': zeitraumVon,
      'zeitraumBis': zeitraumBis,
      'anzahlFahrttage': anzahlFahrttage,
      'fahrerName': fahrerName,
      'vonPersonId': vonPersonId,
      'vonPersonName': vonPersonName,
      'vonAdresse': vonAdresse,
      'nachPersonId': nachPersonId,
      'nachLabel': nachLabel,
      'nachAdresse': nachAdresse,
      'nachIstArbeitsplatz': nachIstArbeitsplatz,
      'entfernungKm': entfernungKm,
      'kostenProKm': kostenProKm,
      'anzahlMitfahrende': anzahlMitfahrende,
      'mitfahrendeIds': mitfahrendeIds,
      'mitfahrendeNamen': mitfahrendeNamen,
      'verguetungFahrerEinfach': verguetungFahrerEinfach,
      'verguetungFahrerHinUndRueckTag': verguetungFahrerHinUndRueckTag,
      'verguetungFahrerMonat': verguetungFahrerMonat,
      'kostenProMitfahrerEinfach': kostenProMitfahrerEinfach,
      'kostenProMitfahrerHinUndRueckTag': kostenProMitfahrerHinUndRueckTag,
      'kostenProMitfahrerMonat': kostenProMitfahrerMonat,
    };
  }
}

/// Kostenaufteilung für einen einzelnen Mitfahrer innerhalb einer Monatsabrechnung.
class MitfahrerAbrechnungInfo {
  final String mitfahrerId;
  final String mitfahrerName;
  final int reihenfolge; // 1-basierte Abholposition (1 = 1. Mitfahrer, 2 = 2. Mitfahrer, ...)
  final int anzahlFahrttage;
  final double kostenProTagEinfach;
  final double kostenProTagHinUndRueck; // Tagesbetrag inkl. Hin- und Rückfahrt (verdoppelt)
  final double gesamtKostenMonat; // Monatsbetrag inkl. Hin- und Rückfahrt

  const MitfahrerAbrechnungInfo({
    required this.mitfahrerId,
    required this.mitfahrerName,
    required this.reihenfolge,
    required this.anzahlFahrttage,
    required this.kostenProTagEinfach,
    required this.kostenProTagHinUndRueck,
    required this.gesamtKostenMonat,
  });

  String get kostenProTagFormatted =>
      '${kostenProTagHinUndRueck.toStringAsFixed(2).replaceAll('.', ',')} €';

  String get gesamtKostenMonatFormatted =>
      '${gesamtKostenMonat.toStringAsFixed(2).replaceAll('.', ',')} €';

  factory MitfahrerAbrechnungInfo.fromJson(Map<String, dynamic> json) {
    return MitfahrerAbrechnungInfo(
      mitfahrerId: (json['mitfahrerId'] ?? json['mitfahrerid'])?.toString() ?? '',
      mitfahrerName: (json['mitfahrerName'] ?? json['mitfahrername'])?.toString() ?? '',
      reihenfolge: MitfahrerRouteInfo._parseInt(json['reihenfolge'] ?? 1),
      anzahlFahrttage: MitfahrerRouteInfo._parseInt(
        json['anzahlFahrttage'] ?? json['anzahlfahrttage'] ?? 0,
      ),
      kostenProTagEinfach: MitfahrerRouteInfo._parseDouble(
        json['kostenProTagEinfach'] ?? json['kostenprotageinfach'],
      ),
      kostenProTagHinUndRueck: MitfahrerRouteInfo._parseDouble(
        json['kostenProTagHinUndRueck'] ??
            json['kostenprotaghinundrueck'] ??
            json['kostenProTag'],
      ),
      gesamtKostenMonat: MitfahrerRouteInfo._parseDouble(
        json['gesamtKostenMonat'] ??
            json['gesamtkostenmonat'] ??
            json['betrag'] ??
            json['anteilBetrag'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'mitfahrerId': mitfahrerId,
      'mitfahrerName': mitfahrerName,
      'reihenfolge': reihenfolge,
      'anzahlFahrttage': anzahlFahrttage,
      'kostenProTagEinfach': kostenProTagEinfach,
      'kostenProTagHinUndRueck': kostenProTagHinUndRueck,
      'gesamtKostenMonat': gesamtKostenMonat,
    };
  }
}

/// Abgelegte Monatsabrechnung einer Fahrgemeinschaft für einen bestimmten Monat (MM/JJJJ).
/// Speichert die Gesamtvergütung des Fahrers (bzw. aller Fahrer bei Fahrerwechsel) sowie
/// die Aufteilung auf die Mitfahrenden und die Teilzeiträume (verschiedene Fahrstrecken im Monat).
class MonatsAbrechnung {
  final String monat; // Notation MM/JJJJ (z. B. "11/2026")
  final int monatZahl; // 1..12
  final int jahr; // z. B. 2026
  final String zeitraumVon; // Berücksichtigter Beginn im Monat (TT.MM.JJJJ)
  final String zeitraumBis; // Berücksichtigtes Ende im Monat (TT.MM.JJJJ)
  final int anzahlFahrttage; // Montag-Freitag ohne Feiertage im berücksichtigten Zeitraum
  final int anzahlFeiertageWerktags; // Auf Mo-Fr fallende Feiertage im Zeitraum
  final List<String> feiertageListe; // Namen & Daten der abgezogenen Feiertage
  final String fahrerId;
  final String fahrerName;
  final double kostenProKm;
  final double verguetungsStreckeKmEinfach; // Summe km ab 1. Mitfahrer bis Arbeitsplatz (einfach)
  final double verguetungsStreckeKmHinUndRueckTag; // Verdoppelt wegen Hin- und Rückfahrt
  final double verguetungFahrerProTag; // Vergütung des Fahrers pro Tag (bei mehreren Zeiträumen Ø/Tag)
  final double gesamtKosten; // Gesamtvergütung im Monat = Gesamtkosten
  final List<FahrerAbrechnungInfo> fahrerAufteilung; // Bei Fahrerwechsel Vergütung pro Fahrer
  final List<MitfahrerAbrechnungInfo> mitfahrerAufteilung;
  final List<AbrechnungsStreckeInfo> streckenDetails;
  final List<TeilzeitraumAbrechnung> teilzeitraeume; // Aufschlüsselung nach Fahrstrecken-Zeiträumen
  final String? berechnetAm;

  const MonatsAbrechnung({
    required this.monat,
    required this.monatZahl,
    required this.jahr,
    required this.zeitraumVon,
    required this.zeitraumBis,
    required this.anzahlFahrttage,
    this.anzahlFeiertageWerktags = 0,
    this.feiertageListe = const [],
    required this.fahrerId,
    required this.fahrerName,
    required this.kostenProKm,
    required this.verguetungsStreckeKmEinfach,
    required this.verguetungsStreckeKmHinUndRueckTag,
    required this.verguetungFahrerProTag,
    required this.gesamtKosten,
    this.fahrerAufteilung = const [],
    required this.mitfahrerAufteilung,
    this.streckenDetails = const [],
    this.teilzeitraeume = const [],
    this.berechnetAm,
  });

  bool get hatMehrereTeilzeitraeume => teilzeitraeume.length > 1;
  bool get hatMehrereFahrer => fahrerAufteilung.length > 1;

  /// Monat immer zuverlässig in der Notation MM/JJJJ (z. B. "11/2026")
  String get monatFormatted {
    final strict = Fahrgemeinschaft.parseStrictMonatJahr(monat);
    if (strict != null) {
      return Fahrgemeinschaft.formatMonatJahr(strict.monat, strict.jahr);
    }
    if (monatZahl >= 1 && monatZahl <= 12 && jahr >= 1900 && jahr <= 2200) {
      return Fahrgemeinschaft.formatMonatJahr(monatZahl, jahr);
    }
    final parsed = Fahrgemeinschaft.parseMonatJahr(monat);
    if (parsed != null) {
      return Fahrgemeinschaft.formatMonatJahr(parsed.monat, parsed.jahr);
    }
    return monat;
  }

  /// Prüft, ob der Monat dieser Abrechnung vollständig in der Vergangenheit liegt.
  bool istVollstaendigInVergangenheit({DateTime? now}) {
    return Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(
      monatZahl,
      jahr,
      now: now,
    );
  }

  /// Prüft, ob der Monat dieser Abrechnung ganz oder teilweise in der Zukunft liegt.
  bool istGanzOderTeilweiseInZukunft({DateTime? now}) =>
      !istVollstaendigInVergangenheit(now: now);

  String get gesamtKostenFormatted =>
      '${gesamtKosten.toStringAsFixed(2).replaceAll('.', ',')} €';

  String get verguetungFahrerProTagFormatted =>
      '${verguetungFahrerProTag.toStringAsFixed(2).replaceAll('.', ',')} €';

  String get kostenProKmFormatted =>
      '${kostenProKm.toStringAsFixed(2).replaceAll('.', ',')} €/km';

  String get verguetungsStreckeEinfachFormatted {
    if (verguetungsStreckeKmEinfach <= 0) return '0 km';
    if (verguetungsStreckeKmEinfach == verguetungsStreckeKmEinfach.roundToDouble()) {
      return '${verguetungsStreckeKmEinfach.toInt()} km';
    }
    return '${verguetungsStreckeKmEinfach.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  String get verguetungsStreckeHinUndRueckFormatted {
    if (verguetungsStreckeKmHinUndRueckTag <= 0) return '0 km';
    if (verguetungsStreckeKmHinUndRueckTag ==
        verguetungsStreckeKmHinUndRueckTag.roundToDouble()) {
      return '${verguetungsStreckeKmHinUndRueckTag.toInt()} km';
    }
    return '${verguetungsStreckeKmHinUndRueckTag.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  MitfahrerAbrechnungInfo? getAnteilForMitfahrer(String personId) {
    for (final m in mitfahrerAufteilung) {
      if (m.mitfahrerId == personId) return m;
    }
    return null;
  }

  factory MonatsAbrechnung.fromJson(Map<String, dynamic> json) {
    final rawAufteilung = json['mitfahrerAufteilung'] ??
        json['mitfahreraufteilung'] ??
        json['aufteilung'];
    final rawFahrerAufteilung = json['fahrerAufteilung'] ?? json['fahreraufteilung'];
    final rawStrecken = json['streckenDetails'] ?? json['streckendetails'];
    final rawTeilzeitraeume = json['teilzeitraeume'] ?? json['teilZeitraeume'];
    final rawFeiertage = json['feiertageListe'] ?? json['feiertageliste'];

    List<dynamic> decodeListIfString(dynamic raw) {
      if (raw is List) return raw;
      if (raw is String && raw.trim().startsWith('[')) {
        try {
          final decoded = jsonDecode(raw.trim());
          if (decoded is List) return decoded;
        } catch (_) {}
      }
      return const [];
    }

    final parsedAufteilung = <MitfahrerAbrechnungInfo>[];
    for (final item in decodeListIfString(rawAufteilung)) {
      if (item is Map) {
        parsedAufteilung.add(
          MitfahrerAbrechnungInfo.fromJson(Map<String, dynamic>.from(item)),
        );
      }
    }

    final parsedFahrerAufteilung = <FahrerAbrechnungInfo>[];
    for (final item in decodeListIfString(rawFahrerAufteilung)) {
      if (item is Map) {
        parsedFahrerAufteilung.add(
          FahrerAbrechnungInfo.fromJson(Map<String, dynamic>.from(item)),
        );
      }
    }

    final parsedStrecken = <AbrechnungsStreckeInfo>[];
    for (final item in decodeListIfString(rawStrecken)) {
      if (item is Map) {
        parsedStrecken.add(
          AbrechnungsStreckeInfo.fromJson(Map<String, dynamic>.from(item)),
        );
      }
    }

    final parsedTeilzeitraeume = <TeilzeitraumAbrechnung>[];
    for (final item in decodeListIfString(rawTeilzeitraeume)) {
      if (item is Map) {
        parsedTeilzeitraeume.add(
          TeilzeitraumAbrechnung.fromJson(Map<String, dynamic>.from(item)),
        );
      }
    }

    final monatStr = (json['monat'] ?? '').toString().trim();
    final strictMonatJahr = Fahrgemeinschaft.parseStrictMonatJahr(monatStr);
    final rawMonatZahl = MitfahrerRouteInfo._parseInt(
      json['monatZahl'] ?? json['monatzahl'],
    );
    final rawJahr = MitfahrerRouteInfo._parseInt(json['jahr']);
    final hasValidRawFields =
        rawMonatZahl >= 1 && rawMonatZahl <= 12 && rawJahr >= 1900 && rawJahr <= 2200;
    final flexibleMonatJahr =
        strictMonatJahr ?? Fahrgemeinschaft.parseMonatJahr(monatStr);

    final resolvedMonatZahl = strictMonatJahr?.monat ??
        (hasValidRawFields ? rawMonatZahl : null) ??
        flexibleMonatJahr?.monat ??
        1;
    final resolvedJahr = strictMonatJahr?.jahr ??
        (hasValidRawFields ? rawJahr : null) ??
        flexibleMonatJahr?.jahr ??
        DateTime.now().year;
    final normalizedMonat = (strictMonatJahr != null ||
            hasValidRawFields ||
            flexibleMonatJahr != null)
        ? Fahrgemeinschaft.formatMonatJahr(resolvedMonatZahl, resolvedJahr)
        : monatStr;

    final rawZeitraumVon = (json['zeitraumVon'] ?? json['zeitraumvon'])?.toString() ?? '';
    final rawZeitraumBis = (json['zeitraumBis'] ?? json['zeitraumbis'])?.toString() ?? '';

    return MonatsAbrechnung(
      monat: normalizedMonat,
      monatZahl: resolvedMonatZahl,
      jahr: resolvedJahr,
      zeitraumVon: Fahrgemeinschaft.formatDateString(rawZeitraumVon),
      zeitraumBis: Fahrgemeinschaft.formatDateString(rawZeitraumBis),
      anzahlFahrttage: MitfahrerRouteInfo._parseInt(
        json['anzahlFahrttage'] ?? json['anzahlfahrttage'] ?? 0,
      ),
      anzahlFeiertageWerktags: MitfahrerRouteInfo._parseInt(
        json['anzahlFeiertageWerktags'] ?? json['anzahlfeiertagewerktags'] ?? 0,
      ),
      feiertageListe: Fahrgemeinschaft._parseStringList(rawFeiertage),
      fahrerId: (json['fahrerId'] ?? json['fahrerid'])?.toString() ?? '',
      fahrerName: (json['fahrerName'] ?? json['fahrername'])?.toString() ?? '',
      kostenProKm: MitfahrerRouteInfo._parseDouble(
        json['kostenProKm'] ?? json['kostenprokm'],
      ),
      verguetungsStreckeKmEinfach: MitfahrerRouteInfo._parseDouble(
        json['verguetungsStreckeKmEinfach'] ?? json['verguetungsstreckekmeinfach'],
      ),
      verguetungsStreckeKmHinUndRueckTag: MitfahrerRouteInfo._parseDouble(
        json['verguetungsStreckeKmHinUndRueckTag'] ??
            json['verguetungsstreckekmhinundruecktag'],
      ),
      verguetungFahrerProTag: MitfahrerRouteInfo._parseDouble(
        json['verguetungFahrerProTag'] ?? json['verguetungfahrerprotag'],
      ),
      gesamtKosten: MitfahrerRouteInfo._parseDouble(
        json['gesamtKosten'] ?? json['gesamtkosten'] ?? json['gesamtBetrag'],
      ),
      fahrerAufteilung: parsedFahrerAufteilung,
      mitfahrerAufteilung: parsedAufteilung,
      streckenDetails: parsedStrecken,
      teilzeitraeume: parsedTeilzeitraeume,
      berechnetAm: (json['berechnetAm'] ?? json['berechnetam'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'monat': monatFormatted,
      'monatZahl': monatZahl,
      'jahr': jahr,
      'zeitraumVon': zeitraumVon,
      'zeitraumBis': zeitraumBis,
      'anzahlFahrttage': anzahlFahrttage,
      'anzahlFeiertageWerktags': anzahlFeiertageWerktags,
      'feiertageListe': feiertageListe,
      'fahrerId': fahrerId,
      'fahrerName': fahrerName,
      'kostenProKm': kostenProKm,
      'verguetungsStreckeKmEinfach': verguetungsStreckeKmEinfach,
      'verguetungsStreckeKmHinUndRueckTag': verguetungsStreckeKmHinUndRueckTag,
      'verguetungFahrerProTag': verguetungFahrerProTag,
      'gesamtKosten': gesamtKosten,
      'fahrerAufteilung': fahrerAufteilung.map((f) => f.toJson()).toList(),
      'mitfahrerAufteilung': mitfahrerAufteilung.map((m) => m.toJson()).toList(),
      'streckenDetails': streckenDetails.map((s) => s.toJson()).toList(),
      'teilzeitraeume': teilzeitraeume.map((t) => t.toJson()).toList(),
      'berechnetAm': berechnetAm,
    };
  }
}

class Fahrgemeinschaft {
  final String id;
  final String createdByUserId;
  final String createdByUserEmail;
  final String datumVon; // ISO-Datum (YYYY-MM-DD) oder TT.MM.JJJJ
  final String datumBis; // ISO-Datum (YYYY-MM-DD) oder TT.MM.JJJJ
  final String fahrerId; // Primärer/aktueller Fahrer (Kompatibilität & Übersicht)
  final List<String> teilnehmerIds; // Alle beteiligten Personen-IDs (Fahrer zuerst, danach Mitfahrer)
  final List<FahrgemeinschaftTeilnehmer> teilnehmerListe; // Zeitlich abgegrenzte Mitgliedschaften (Mehrfach-Zeiträume & Fahrerwechsel möglich)
  final List<FahrstreckeZeitraum> fahrstrecken; // Zeitlich abgegrenzte optimale Fahrstrecken (Tabellenblatt 'Fahrstrecken', Option B)
  final List<MitfahrerRouteInfo> mitfahrerRouten; // Aktive/aktuelle Mitfahrer-Routen (Projektion / Abwärtskompatibilität)
  final double? gesamtEntfernungKm; // Gesamte Fahrtstrecke der aktuellen Fahrstrecke (optional)
  final int? gesamtZeitdauerMinuten; // Gesamte Fahrtdauer der aktuellen Fahrstrecke in Minuten (optional)
  final List<MonatsAbrechnung> monatsAbrechnungen; // Abgelegte Monatsabrechnungen pro Monat (MM/JJJJ)
  final String? updatedAt;

  Fahrgemeinschaft._internal({
    required this.id,
    required this.createdByUserId,
    required this.createdByUserEmail,
    required this.datumVon,
    required this.datumBis,
    required this.fahrerId,
    required this.teilnehmerIds,
    required this.teilnehmerListe,
    required this.fahrstrecken,
    required this.mitfahrerRouten,
    required this.gesamtEntfernungKm,
    required this.gesamtZeitdauerMinuten,
    required this.monatsAbrechnungen,
    required this.updatedAt,
  });

  factory Fahrgemeinschaft({
    required String id,
    String createdByUserId = '',
    String createdByUserEmail = '',
    required String datumVon,
    required String datumBis,
    String fahrerId = '',
    List<String> teilnehmerIds = const [],
    List<FahrgemeinschaftTeilnehmer> teilnehmerListe = const [],
    List<FahrstreckeZeitraum> fahrstrecken = const [],
    List<MitfahrerRouteInfo> mitfahrerRouten = const [],
    double? gesamtEntfernungKm,
    int? gesamtZeitdauerMinuten,
    List<MonatsAbrechnung> monatsAbrechnungen = const [],
    String? updatedAt,
  }) {
    final normalizedFahrstrecken = _normalizeFahrstrecken(fahrstrecken);

    // 1. TeilnehmerListe normalisieren oder aus Legacy-Feldern (fahrerId + teilnehmerIds) ableiten
    List<FahrgemeinschaftTeilnehmer> resolvedTeilnehmerListe;
    if (teilnehmerListe.isNotEmpty) {
      resolvedTeilnehmerListe = _normalizeTeilnehmerListe(
        fgId: id,
        fgVon: datumVon,
        fgBis: datumBis,
        entries: teilnehmerListe,
        updatedAt: updatedAt,
      );
    } else {
      final normRouten = _normalizeRouten(fahrerId, mitfahrerRouten);
      final normIds = _normalizeTeilnehmer(fahrerId, teilnehmerIds, normRouten);
      resolvedTeilnehmerListe = _synthesizeTeilnehmerListe(
        fgId: id,
        fgVon: datumVon,
        fgBis: datumBis,
        fahrerId: fahrerId,
        teilnehmerIds: normIds,
        mitfahrerRouten: normRouten,
        updatedAt: updatedAt,
      );
    }

    // 2. Aktive Fahrstrecke (falls vorhanden) für Projektion ermitteln
    final activeFs = _pickAktuelleFahrstrecke(normalizedFahrstrecken);

    // 3. Primären Fahrer ableiten
    var resolvedFahrerId = fahrerId.trim();
    if (resolvedFahrerId.isEmpty && activeFs != null && activeFs.fahrerId.isNotEmpty) {
      resolvedFahrerId = activeFs.fahrerId;
    }
    if (resolvedFahrerId.isEmpty) {
      for (final t in resolvedTeilnehmerListe) {
        if (t.istFahrer && t.personId.isNotEmpty) {
          resolvedFahrerId = t.personId;
          break;
        }
      }
    }

    // 4. Aktive Routen (entweder explizit übergeben oder aus aktueller Fahrstrecke projiziert)
    final resolvedRouten = mitfahrerRouten.isNotEmpty
        ? _normalizeRouten(resolvedFahrerId, mitfahrerRouten)
        : (activeFs != null
            ? _normalizeRouten(activeFs.fahrerId, activeFs.mitfahrerRouten)
            : const <MitfahrerRouteInfo>[]);

    // 5. Distinct Teilnehmer-IDs ableiten
    final rawIds = <String>[
      if (resolvedFahrerId.isNotEmpty) resolvedFahrerId,
      ...teilnehmerIds,
      ...resolvedTeilnehmerListe.map((t) => t.personId),
    ];
    final resolvedTeilnehmerIds =
        _normalizeTeilnehmer(resolvedFahrerId, rawIds, resolvedRouten);

    final resolvedGesamtKm = gesamtEntfernungKm ?? activeFs?.gesamtEntfernungKm;
    final resolvedGesamtMin = gesamtZeitdauerMinuten ?? activeFs?.gesamtZeitdauerMinuten;

    return Fahrgemeinschaft._internal(
      id: id,
      createdByUserId: createdByUserId,
      createdByUserEmail: createdByUserEmail,
      datumVon: datumVon,
      datumBis: datumBis,
      fahrerId: resolvedFahrerId,
      teilnehmerIds: resolvedTeilnehmerIds,
      teilnehmerListe: resolvedTeilnehmerListe,
      fahrstrecken: normalizedFahrstrecken,
      mitfahrerRouten: resolvedRouten,
      gesamtEntfernungKm: resolvedGesamtKm,
      gesamtZeitdauerMinuten: resolvedGesamtMin,
      monatsAbrechnungen: _normalizeAbrechnungen(monatsAbrechnungen),
      updatedAt: updatedAt,
    );
  }

  static List<FahrstreckeZeitraum> _normalizeFahrstrecken(
    List<FahrstreckeZeitraum> list,
  ) {
    if (list.isEmpty) return const [];
    final copy = List<FahrstreckeZeitraum>.from(list);
    copy.sort((a, b) {
      final da = parseDate(a.datumVon);
      final db = parseDate(b.datumVon);
      if (da == null && db == null) return 0;
      if (da == null) return -1;
      if (db == null) return 1;
      return da.compareTo(db);
    });
    return List.unmodifiable(copy);
  }

  static FahrstreckeZeitraum? _pickAktuelleFahrstrecke(
    List<FahrstreckeZeitraum> list, {
    DateTime? now,
  }) {
    if (list.isEmpty) return null;
    final ref = now ?? DateTime.now();
    for (final fs in list) {
      if (fs.istGueltigAm(ref)) return fs;
    }
    return list.last;
  }

  static List<FahrgemeinschaftTeilnehmer> _normalizeTeilnehmerListe({
    required String fgId,
    required String fgVon,
    required String fgBis,
    required List<FahrgemeinschaftTeilnehmer> entries,
    String? updatedAt,
  }) {
    final fgVonFmt = formatDateString(fgVon);
    final fgBisFmt = formatDateString(fgBis);
    final result = <FahrgemeinschaftTeilnehmer>[];
    final usedIds = <String>{};

    for (int i = 0; i < entries.length; i++) {
      final e = entries[i];
      if (e.personId.trim().isEmpty) continue;
      final von = e.datumVon.trim().isNotEmpty ? formatDateString(e.datumVon) : fgVonFmt;
      final bis = e.datumBis.trim().isNotEmpty ? formatDateString(e.datumBis) : fgBisFmt;
      var entryId = e.id.trim();
      if (entryId.isEmpty || usedIds.contains(entryId)) {
        entryId = '${fgId.isNotEmpty ? fgId : 'fg'}_${e.personId.trim()}_${i + 1}';
        var suffix = i + 1;
        while (usedIds.contains(entryId)) {
          suffix++;
          entryId = '${fgId.isNotEmpty ? fgId : 'fg'}_${e.personId.trim()}_$suffix';
        }
      }
      usedIds.add(entryId);
      result.add(
        e.copyWith(
          id: entryId,
          fahrgemeinschaftId: fgId.isNotEmpty ? fgId : e.fahrgemeinschaftId,
          personId: e.personId.trim(),
          rolle: e.istFahrer ? 'Fahrer' : 'Mitfahrer',
          datumVon: von,
          datumBis: bis,
          updatedAt: e.updatedAt ?? updatedAt,
        ),
      );
    }

    result.sort((a, b) {
      if (a.istFahrer && !b.istFahrer) return -1;
      if (!a.istFahrer && b.istFahrer) return 1;
      final da = parseDate(a.datumVon);
      final db = parseDate(b.datumVon);
      if (da != null && db != null) {
        final cmp = da.compareTo(db);
        if (cmp != 0) return cmp;
      }
      return a.reihenfolge.compareTo(b.reihenfolge);
    });
    return List.unmodifiable(result);
  }

  static List<FahrgemeinschaftTeilnehmer> _synthesizeTeilnehmerListe({
    required String fgId,
    required String fgVon,
    required String fgBis,
    required String fahrerId,
    required List<String> teilnehmerIds,
    required List<MitfahrerRouteInfo> mitfahrerRouten,
    String? updatedAt,
  }) {
    final von = formatDateString(fgVon);
    final bis = formatDateString(fgBis);
    final cleanFahrerId = fahrerId.trim();
    final list = <FahrgemeinschaftTeilnehmer>[];
    if (cleanFahrerId.isNotEmpty) {
      list.add(
        FahrgemeinschaftTeilnehmer(
          id: '${fgId}_$cleanFahrerId',
          fahrgemeinschaftId: fgId,
          personId: cleanFahrerId,
          rolle: 'Fahrer',
          datumVon: von,
          datumBis: bis,
          reihenfolge: 0,
          vonIstFahrer: true,
          updatedAt: updatedAt,
        ),
      );
    }
    final mIds = teilnehmerIds.where((tid) => tid != cleanFahrerId).toList();
    for (int i = 0; i < mIds.length; i++) {
      final mId = mIds[i];
      MitfahrerRouteInfo? rInfo;
      for (final r in mitfahrerRouten) {
        if (r.mitfahrerId == mId) {
          rInfo = r;
          break;
        }
      }
      list.add(
        FahrgemeinschaftTeilnehmer(
          id: '${fgId}_$mId',
          fahrgemeinschaftId: fgId,
          personId: mId,
          rolle: 'Mitfahrer',
          datumVon: von,
          datumBis: bis,
          reihenfolge: i + 1,
          vonPersonId: rInfo?.vonPersonId ?? (i == 0 ? cleanFahrerId : mIds[i - 1]),
          vonPersonName: rInfo?.vonPersonName ?? '',
          vonIstFahrer: rInfo?.vonIstFahrer ?? (i == 0),
          vonAdresse: rInfo?.vonAdresse ?? '',
          nachAdresse: rInfo?.nachAdresse ?? '',
          entfernungKm: rInfo?.entfernungKm ?? 0.0,
          zeitdauerMinuten: rInfo?.zeitdauerMinuten ?? 0,
          zeitdauerSekunden: rInfo?.zeitdauerSekunden ?? 0,
          updatedAt: updatedAt,
        ),
      );
    }
    return List.unmodifiable(list);
  }

  /// Gibt die aktuell gültige Fahrstrecke zurück (oder die letzte vorhandene).
  FahrstreckeZeitraum? get aktuelleFahrstrecke =>
      _pickAktuelleFahrstrecke(fahrstrecken);

  /// Gibt alle effektiven Fahrstrecken zurück: falls bereits zeitliche Fahrstrecken
  /// vorliegen, diese; ansonsten eine synthetische Fahrstrecke aus den Basisdaten.
  List<FahrstreckeZeitraum> get effektiveFahrstrecken {
    if (fahrstrecken.isNotEmpty) return fahrstrecken;
    if (fahrerId.isEmpty && mitfahrerRouten.isEmpty) return const [];
    return [
      FahrstreckeZeitraum(
        id: '${id}_fs_1',
        fahrgemeinschaftId: id,
        datumVon: datumVonFormatted,
        datumBis: datumBisFormatted,
        grund: 'Beginn Fahrgemeinschaft',
        fahrerId: fahrerId,
        mitfahrerRouten: mitfahrerRouten,
        gesamtEntfernungKm: gesamtEntfernungKm,
        gesamtZeitdauerMinuten: gesamtZeitdauerMinuten,
        updatedAt: updatedAt,
      ),
    ];
  }

  /// Alle eindeutigen Personen-IDs, die in irgendeinem Zeitraum Fahrer oder Mitfahrer sind.
  List<String> get alleBeteiligtenPersonIds {
    final ids = <String>[];
    for (final t in teilnehmerListe) {
      if (t.personId.isNotEmpty && !ids.contains(t.personId)) {
        ids.add(t.personId);
      }
    }
    for (final tid in teilnehmerIds) {
      if (tid.isNotEmpty && !ids.contains(tid)) {
        ids.add(tid);
      }
    }
    return ids;
  }

  /// Alle Fahrer-Zeiträume (sortiert nach datumVon).
  List<FahrgemeinschaftTeilnehmer> get fahrerZeitraeme =>
      teilnehmerListe.where((t) => t.istFahrer).toList(growable: false);

  /// Alle Mitfahrer-Zeiträume (sortiert nach datumVon).
  List<FahrgemeinschaftTeilnehmer> get mitfahrerZeitraeme =>
      teilnehmerListe.where((t) => !t.istFahrer).toList(growable: false);

  /// True, wenn im Verlauf der Fahrgemeinschaft mehr als ein Fahrer eingetragen ist.
  bool get hatMehrereFahrer =>
      fahrerZeitraeme.map((f) => f.personId).toSet().length > 1;

  /// Prüft, ob eine Person in irgendeinem Zeitraum beteiligt ist.
  bool istPersonBeteiligt(String personId) =>
      personId.isNotEmpty && alleBeteiligtenPersonIds.contains(personId);

  /// Validiert die zeitlichen Teilnehmer-Einträge auf Konsistenz:
  /// - datumVon <= datumBis
  /// - innerhalb des FG-Zeitraums
  /// - keine sich überschneidenden Fahrer-Zeiträume
  /// - keine sich überschneidenden Einträge derselben Person am selben Tag
  List<String> validateTeilnehmerListe({List<Person> allePersonen = const []}) {
    final errors = <String>[];
    final fgStart = parseDate(datumVon);
    final fgEnd = parseDate(datumBis);

    String nameOf(FahrgemeinschaftTeilnehmer t) {
      if (t.personName.isNotEmpty) return t.personName;
      for (final p in allePersonen) {
        if (p.id == t.personId) return p.fullName;
      }
      return t.personId;
    }

    final normalized = <({
      FahrgemeinschaftTeilnehmer entry,
      DateTime? von,
      DateTime? bis,
    })>[];

    for (final t in teilnehmerListe) {
      final von = parseDate(t.datumVon) ?? fgStart;
      final bis = parseDate(t.datumBis) ?? fgEnd;
      if (von != null && bis != null && von.isAfter(bis)) {
        errors.add(
          '${nameOf(t)} (${t.rolle}): "Datum von" (${t.datumVonFormatted}) liegt nach "Datum bis" (${t.datumBisFormatted}).',
        );
      }
      if (fgStart != null && von != null && von.isBefore(fgStart)) {
        errors.add(
          '${nameOf(t)} (${t.rolle}): Beginn (${t.datumVonFormatted}) liegt vor Beginn der Fahrgemeinschaft ($datumVonFormatted).',
        );
      }
      if (fgEnd != null && bis != null && bis.isAfter(fgEnd)) {
        errors.add(
          '${nameOf(t)} (${t.rolle}): Ende (${t.datumBisFormatted}) liegt nach Ende der Fahrgemeinschaft ($datumBisFormatted).',
        );
      }
      normalized.add((entry: t, von: von, bis: bis));
    }

    // Überschneidungen prüfen
    for (int i = 0; i < normalized.length; i++) {
      for (int j = i + 1; j < normalized.length; j++) {
        final a = normalized[i];
        final b = normalized[j];
        if (a.von == null || a.bis == null || b.von == null || b.bis == null) continue;
        final overlaps = !a.bis!.isBefore(b.von!) && !b.bis!.isBefore(a.von!);
        if (!overlaps) continue;

        if (a.entry.istFahrer && b.entry.istFahrer) {
          errors.add(
            'Fahrer-Zeiträume überschneiden sich: ${nameOf(a.entry)} (${a.entry.zeitraumFormatted}) und ${nameOf(b.entry)} (${b.entry.zeitraumFormatted}).',
          );
        }
        if (a.entry.personId == b.entry.personId) {
          errors.add(
            '${nameOf(a.entry)} hat sich überschneidende Zeiträume (${a.entry.zeitraumFormatted} und ${b.entry.zeitraumFormatted}).',
          );
        }
      }
    }

    return errors;
  }

  /// Erzeugt vollautomatisch alle zeitlich abgegrenzten Fahrstrecken-Zeiträume aus:
  /// - Beginn/Ende der Fahrgemeinschaft
  /// - Beginn/Ende der Mitgliedschaften (inkl. Mehrfach-Zeiträume & Fahrerwechsel)
  /// - Zeitlich abgegrenzten Adressänderungen der beteiligten Personen ('PersonAdressen')
  ///
  /// Vergleicht jeden erzeugten Zeitraum anhand seiner deterministischen Signatur mit
  /// bestehenden [fahrstrecken], sodass NUR betroffene Fahrstreckenzeiträume angepasst
  /// bzw. neu ermittelt werden müssen!
  FahrstreckenPlanErgebnis generateFahrstreckenPlan(List<Person> allePersonen) {
    final fgStart = parseDate(datumVon);
    final fgEnd = parseDate(datumBis);
    if (fgStart == null || fgEnd == null || fgStart.isAfter(fgEnd)) {
      return const FahrstreckenPlanErgebnis(eintraege: [], hasChanges: false);
    }

    final personById = <String, Person>{
      for (final p in allePersonen) p.id: p,
    };

    DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);
    String fmtDate(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

    String nameFor(String pid) {
      final p = personById[pid];
      if (p != null && p.fullName.isNotEmpty) return p.fullName;
      for (final t in teilnehmerListe) {
        if (t.personId == pid && t.personName.isNotEmpty) return t.personName;
      }
      return pid;
    }

    // 1. Alle möglichen Zeitgrenzen (Ereignistage) innerhalb [fgStart, fgEnd] sammeln
    final boundarySet = <DateTime>{fgStart};
    final activeEntries = teilnehmerListe.isNotEmpty
        ? teilnehmerListe
        : _synthesizeTeilnehmerListe(
            fgId: id,
            fgVon: datumVon,
            fgBis: datumBis,
            fahrerId: fahrerId,
            teilnehmerIds: teilnehmerIds,
            mitfahrerRouten: mitfahrerRouten,
            updatedAt: updatedAt,
          );

    for (final t in activeEntries) {
      final rawVon = parseDate(t.datumVon) ?? fgStart;
      final rawBis = parseDate(t.datumBis) ?? fgEnd;
      final effVon = rawVon.isBefore(fgStart) ? fgStart : rawVon;
      final effBis = rawBis.isAfter(fgEnd) ? fgEnd : rawBis;
      if (effVon.isAfter(effBis)) continue;
      if (effVon.isAfter(fgStart)) boundarySet.add(effVon);
      final dayAfter = addDays(effBis, 1);
      if (!dayAfter.isAfter(fgEnd)) boundarySet.add(dayAfter);
    }

    // Adresswechsel-Grenzen aller beteiligten Personen berücksichtigen
    for (final pid in alleBeteiligtenPersonIds) {
      final person = personById[pid];
      if (person == null) continue;
      for (final adr in person.effektiveAdressen) {
        final aVon = PersonAdresseZeitraum.parseDate(adr.datumVon);
        final aBis = PersonAdresseZeitraum.parseDate(adr.datumBis);
        if (aVon != null && aVon.isAfter(fgStart) && !aVon.isAfter(fgEnd)) {
          boundarySet.add(aVon);
        }
        if (aBis != null) {
          final dayAfter = addDays(aBis, 1);
          if (dayAfter.isAfter(fgStart) && !dayAfter.isAfter(fgEnd)) {
            boundarySet.add(dayAfter);
          }
        }
      }
    }

    final boundaries = boundarySet.toList()..sort();

    // 2. Roh-Zeitscheiben bilden und aufeinanderfolgende Scheiben mit gleicher Signatur zusammenführen
    final rawSlices = <({
      DateTime von,
      DateTime bis,
      String fahrerId,
      String fahrerName,
      String fahrerAdresse,
      String zielAdresse,
      List<String> mitfahrerIds,
      Map<String, String> adresseSnapshot,
      String signatur,
    })>[];

    for (int i = 0; i < boundaries.length; i++) {
      final sliceStart = boundaries[i];
      final sliceEnd = (i + 1 < boundaries.length)
          ? addDays(boundaries[i + 1], -1)
          : fgEnd;
      if (sliceStart.isAfter(sliceEnd)) continue;

      // Aktiven Fahrer am Stichtag bestimmen
      String activeFahrerId = '';
      for (final t in activeEntries) {
        if (t.istFahrer && t.istAktivAm(sliceStart, fgStart: fgStart, fgEnd: fgEnd)) {
          activeFahrerId = t.personId;
          break;
        }
      }

      // Aktive Mitfahrer am Stichtag bestimmen (ohne aktuellen Fahrer)
      final activeMitfahrer = <String>[];
      for (final t in activeEntries) {
        if (!t.istFahrer &&
            t.personId != activeFahrerId &&
            t.istAktivAm(sliceStart, fgStart: fgStart, fgEnd: fgEnd) &&
            !activeMitfahrer.contains(t.personId)) {
          activeMitfahrer.add(t.personId);
        }
      }

      // Adress-Snapshot am Stichtag (Wohnort, Arbeitsplatz, Entfernung)
      final fahrerPerson = personById[activeFahrerId];
      final fahrerAdrObj = fahrerPerson?.getAdresseForDate(sliceStart);
      final fahrerAdresse = fahrerAdrObj?.adresse.trim() ?? '';
      var zielAdresse = fahrerAdrObj?.arbeitsplatzAdresse.trim() ?? '';

      final adresseSnapshot = <String, String>{};
      if (activeFahrerId.isNotEmpty) {
        adresseSnapshot[activeFahrerId] =
            '${fahrerAdresse.toLowerCase()}|${(fahrerAdrObj?.arbeitsplatzAdresse.trim() ?? '').toLowerCase()}';
      }

      final sortedMitfahrerForSig = List<String>.from(activeMitfahrer)..sort();
      final mitfahrerSigParts = <String>[];
      for (final mId in sortedMitfahrerForSig) {
        final mp = personById[mId];
        final mAdrObj = mp?.getAdresseForDate(sliceStart);
        final mAddr = mAdrObj?.adresse.trim() ?? '';
        final mWork = mAdrObj?.arbeitsplatzAdresse.trim() ?? '';
        final mDist = (mAdrObj?.entfernungWohnortArbeitsplatz ?? 0.0).toStringAsFixed(1);
        if (zielAdresse.isEmpty && mWork.isNotEmpty) {
          zielAdresse = mWork;
        }
        adresseSnapshot[mId] = '${mAddr.toLowerCase()}|${mWork.toLowerCase()}';
        mitfahrerSigParts.add('$mId:${mAddr.toLowerCase()}:${mWork.toLowerCase()}:$mDist');
      }

      final signatur =
          '$activeFahrerId|${fahrerAdresse.toLowerCase()}|${zielAdresse.toLowerCase()}|${mitfahrerSigParts.join(',')}';

      if (rawSlices.isNotEmpty && rawSlices.last.signatur == signatur) {
        final prev = rawSlices.removeLast();
        rawSlices.add((
          von: prev.von,
          bis: sliceEnd,
          fahrerId: prev.fahrerId,
          fahrerName: prev.fahrerName,
          fahrerAdresse: prev.fahrerAdresse,
          zielAdresse: prev.zielAdresse,
          mitfahrerIds: prev.mitfahrerIds,
          adresseSnapshot: prev.adresseSnapshot,
          signatur: prev.signatur,
        ));
      } else {
        rawSlices.add((
          von: sliceStart,
          bis: sliceEnd,
          fahrerId: activeFahrerId,
          fahrerName: activeFahrerId.isNotEmpty ? nameFor(activeFahrerId) : '',
          fahrerAdresse: fahrerAdresse,
          zielAdresse: zielAdresse,
          mitfahrerIds: activeMitfahrer,
          adresseSnapshot: adresseSnapshot,
          signatur: signatur,
        ));
      }
    }

    // 3. Gründe (Beginn/Ende der Mitgliedschaft, Fahrerwechsel, Adresswechsel) erzeugen
    // und selektiv gegen bestehende Fahrstrecken abgleichen
    final usedExistingIds = <String>{};
    final planEntries = <FahrstreckePlanEintrag>[];

    for (int i = 0; i < rawSlices.length; i++) {
      final cur = rawSlices[i];
      String grund;
      if (i == 0) {
        grund = 'Beginn Fahrgemeinschaft';
      } else {
        final prev = rawSlices[i - 1];
        final reasons = <String>[];

        // a) Fahrerwechsel / Beginn oder Ende Fahrer
        if (prev.fahrerId != cur.fahrerId) {
          if (prev.fahrerId.isNotEmpty && cur.fahrerId.isNotEmpty) {
            reasons.add('Fahrerwechsel: ${prev.fahrerName} → ${cur.fahrerName}');
          } else if (cur.fahrerId.isNotEmpty) {
            reasons.add('Beginn Fahrer: ${cur.fahrerName}');
          } else if (prev.fahrerId.isNotEmpty) {
            reasons.add('Ende Fahrer: ${prev.fahrerName}');
          }
        }

        // b) Beginn / Ende Mitgliedschaft (Mitfahrer)
        final prevMSet = prev.mitfahrerIds.toSet();
        final curMSet = cur.mitfahrerIds.toSet();
        final joined = cur.mitfahrerIds
            .where((mid) => !prevMSet.contains(mid) && mid != prev.fahrerId)
            .toList();
        final left = prev.mitfahrerIds
            .where((mid) => !curMSet.contains(mid) && mid != cur.fahrerId)
            .toList();
        if (joined.isNotEmpty) {
          reasons.add('Beginn Mitgliedschaft: ${joined.map(nameFor).join(', ')}');
        }
        if (left.isNotEmpty) {
          reasons.add('Ende Mitgliedschaft: ${left.map(nameFor).join(', ')}');
        }

        // c) Adresswechsel (bei Personen, die sowohl vorher als auch jetzt aktiv sind)
        final addrChangedNames = <String>[];
        for (final entry in cur.adresseSnapshot.entries) {
          final prevSnap = prev.adresseSnapshot[entry.key];
          if (prevSnap != null && prevSnap != entry.value) {
            final n = nameFor(entry.key);
            if (!addrChangedNames.contains(n)) {
              addrChangedNames.add(n);
            }
          }
        }
        if (addrChangedNames.isNotEmpty) {
          reasons.add('Adresswechsel: ${addrChangedNames.join(', ')}');
        }

        grund = reasons.isNotEmpty ? reasons.join('; ') : 'Änderung Zeitraum';
      }

      final vonStr = fmtDate(cur.von);
      final bisStr = fmtDate(cur.bis);

      // Bestehende Fahrstrecke mit identischer Signatur suchen (exakter Treffer bevorzugt)
      FahrstreckeZeitraum? exactMatch;
      FahrstreckeZeitraum? sigMatch;
      for (final existing in fahrstrecken) {
        if (existing.signatur.isEmpty || existing.signatur != cur.signatur) continue;
        final routeMatchesCount = existing.mitfahrerRouten.length == cur.mitfahrerIds.length;
        final routeReady = cur.fahrerId.isEmpty ||
            cur.mitfahrerIds.isEmpty ||
            (routeMatchesCount && existing.istBerechnet);
        if (!routeReady) continue;

        if (!usedExistingIds.contains(existing.id) &&
            existing.datumVonFormatted == vonStr &&
            existing.datumBisFormatted == bisStr) {
          exactMatch = existing;
          break;
        }
        sigMatch ??= existing;
      }

      if (exactMatch != null) {
        usedExistingIds.add(exactMatch.id);
        final sameReason = exactMatch.grund == grund;
        final reused = sameReason ? exactMatch : exactMatch.copyWith(grund: grund);
        planEntries.add(
          FahrstreckePlanEintrag(
            strecke: reused,
            activeMitfahrerIds: cur.mitfahrerIds,
            needsRouteCalculation: false,
            isUnchanged: sameReason,
          ),
        );
      } else if (sigMatch != null) {
        // Gleiche Konstellation & Adressen -> Route NICHT neu berechnen, nur Zeitraum/Grund anpassen!
        final reuseId = !usedExistingIds.contains(sigMatch.id)
            ? sigMatch.id
            : '${id.isNotEmpty ? id : 'fg'}_fs_${i + 1}_${cur.von.year}${cur.von.month.toString().padLeft(2, '0')}${cur.von.day.toString().padLeft(2, '0')}';
        usedExistingIds.add(reuseId);
        final adjusted = sigMatch.copyWith(
          id: reuseId,
          fahrgemeinschaftId: id,
          datumVon: vonStr,
          datumBis: bisStr,
          grund: grund,
          fahrerName: cur.fahrerName,
          fahrerAdresse: cur.fahrerAdresse,
          zielAdresse: cur.zielAdresse,
          signatur: cur.signatur,
        );
        planEntries.add(
          FahrstreckePlanEintrag(
            strecke: adjusted,
            activeMitfahrerIds: cur.mitfahrerIds,
            needsRouteCalculation: false,
            isUnchanged: false,
          ),
        );
      } else {
        // Betroffener neuer/geänderter Zeitraum -> Route muss neu ermittelt werden!
        final newId =
            '${id.isNotEmpty ? id : 'fg'}_fs_${i + 1}_${cur.von.year}${cur.von.month.toString().padLeft(2, '0')}${cur.von.day.toString().padLeft(2, '0')}';
        final needsCalc = cur.fahrerId.isNotEmpty && cur.mitfahrerIds.isNotEmpty;
        final fresh = FahrstreckeZeitraum(
          id: newId,
          fahrgemeinschaftId: id,
          datumVon: vonStr,
          datumBis: bisStr,
          grund: grund,
          fahrerId: cur.fahrerId,
          fahrerName: cur.fahrerName,
          fahrerAdresse: cur.fahrerAdresse,
          zielAdresse: cur.zielAdresse,
          mitfahrerRouten: const [],
          signatur: cur.signatur,
          berechnetAm: needsCalc ? null : DateTime.now().toIso8601String(),
        );
        planEntries.add(
          FahrstreckePlanEintrag(
            strecke: fresh,
            activeMitfahrerIds: cur.mitfahrerIds,
            needsRouteCalculation: needsCalc,
            isUnchanged: false,
          ),
        );
      }
    }

    final hasChanges = planEntries.length != fahrstrecken.length ||
        planEntries.any((e) => !e.isUnchanged);

    return FahrstreckenPlanErgebnis(
      eintraege: planEntries,
      hasChanges: hasChanges,
    );
  }

  static List<MonatsAbrechnung> _normalizeAbrechnungen(List<MonatsAbrechnung> list) {
    final map = <String, MonatsAbrechnung>{};
    for (final a in list) {
      final key = a.monatFormatted.trim();
      if (key.isNotEmpty) {
        map[key] = a;
      }
    }
    final result = map.values.toList()
      ..sort((a, b) {
        final cmpYear = b.jahr.compareTo(a.jahr);
        if (cmpYear != 0) return cmpYear;
        return b.monatZahl.compareTo(a.monatZahl);
      });
    return List.unmodifiable(result);
  }

  static List<MitfahrerRouteInfo> _normalizeRouten(
    String fahrerId,
    List<MitfahrerRouteInfo> routen,
  ) {
    final cleanFahrerId = fahrerId.trim();
    final filtered = routen
        .where((r) => r.mitfahrerId.isNotEmpty && r.mitfahrerId != cleanFahrerId)
        .toList();
    filtered.sort((a, b) => a.reihenfolge.compareTo(b.reihenfolge));
    final result = <MitfahrerRouteInfo>[];
    final seen = <String>{};
    for (final r in filtered) {
      if (seen.add(r.mitfahrerId)) {
        result.add(r.copyWith(reihenfolge: result.length + 1));
      }
    }
    return List.unmodifiable(result);
  }

  /// Stellt sicher, dass der Fahrer immer an erster Stelle der Teilnehmerliste steht,
  /// gefolgt von den Mitfahrern gemäß der ermittelten optimalen Abhol-Reihenfolge (`mitfahrerRouten`),
  /// und keine Duplikate vorkommen.
  static List<String> _normalizeTeilnehmer(
    String fahrerId,
    List<String> ids,
    List<MitfahrerRouteInfo> routen,
  ) {
    final result = <String>[];
    final cleanFahrerId = fahrerId.trim();
    if (cleanFahrerId.isNotEmpty) {
      result.add(cleanFahrerId);
    }

    final cleanInputIds = <String>[];
    for (final rawId in ids) {
      final clean = rawId.trim();
      if (clean.isNotEmpty && !cleanInputIds.contains(clean)) {
        cleanInputIds.add(clean);
      }
    }

    final sortedRouten = List<MitfahrerRouteInfo>.from(routen)
      ..sort((a, b) => a.reihenfolge.compareTo(b.reihenfolge));

    // Zuerst alle Mitfahrer in der berechneten Reihenfolge einfügen
    for (final r in sortedRouten) {
      final mId = r.mitfahrerId.trim();
      if (mId.isNotEmpty &&
          mId != cleanFahrerId &&
          (cleanInputIds.isEmpty || cleanInputIds.contains(mId)) &&
          !result.contains(mId)) {
        result.add(mId);
      }
    }

    // Danach eventuelle weitere Teilnehmer ergänzen
    for (final clean in cleanInputIds) {
      if (!result.contains(clean)) {
        result.add(clean);
      }
    }
    return List.unmodifiable(result);
  }

  /// IDs aller Mitfahrer in der ermittelten Abhol-Reihenfolge (alle Teilnehmer außer dem Fahrer)
  List<String> get mitfahrerIds =>
      teilnehmerIds.where((id) => id != fahrerId).toList(growable: false);

  /// Anzahl aller Teilnehmer (Fahrer + Mitfahrer)
  int get anzahlTeilnehmer => teilnehmerIds.length;

  /// Anzahl der Mitfahrer (ohne Fahrer)
  int get anzahlMitfahrer => mitfahrerIds.length;

  /// Gibt die abgelegten Routen-Informationen (Kilometer & Zeitdauer) für einen Mitfahrer zurück
  MitfahrerRouteInfo? getRouteInfoForMitfahrer(String personId) {
    for (final r in mitfahrerRouten) {
      if (r.mitfahrerId == personId) return r;
    }
    return null;
  }

  /// Gibt die 1-basierte Abhol-Position eines Mitfahrers zurück (1, 2, ...)
  int? getMitfahrerPosition(String personId) {
    final routeInfo = getRouteInfoForMitfahrer(personId);
    if (routeInfo != null) return routeInfo.reihenfolge;
    final idx = mitfahrerIds.indexOf(personId);
    return idx != -1 ? idx + 1 : null;
  }

  /// Prüft, ob für alle aktuellen Mitfahrer bzw. Fahrstrecken-Zeiträume bereits Routen-Informationen vorliegen
  bool get hatVollstaendigeRoutenInfos {
    if (fahrstrecken.isNotEmpty) {
      return fahrstrecken.every((fs) => fs.istBerechnet || fs.mitfahrerRouten.isEmpty);
    }
    final mIds = mitfahrerIds;
    if (mIds.isEmpty) return true;
    if (mitfahrerRouten.length != mIds.length) return false;
    for (final id in mIds) {
      final info = getRouteInfoForMitfahrer(id);
      if (info == null) return false;
    }
    return true;
  }

  String get gesamtEntfernungFormatted {
    final km = gesamtEntfernungKm;
    if (km == null || km <= 0) return '';
    if (km == km.roundToDouble()) return '${km.toInt()} km';
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  String get gesamtZeitdauerFormatted {
    final min = gesamtZeitdauerMinuten;
    if (min == null || min <= 0) return '';
    if (min >= 60) {
      final std = min ~/ 60;
      final restMin = min % 60;
      if (restMin == 0) return '$std Std.';
      return '$std Std. $restMin Min.';
    }
    return '$min Min.';
  }

  /// Gibt das Personen-Objekt des Fahrers anhand der Personenliste zurück
  Person? getFahrer(List<Person> allePersonen) {
    if (fahrerId.isEmpty) return null;
    for (final p in allePersonen) {
      if (p.id == fahrerId) return p;
    }
    return null;
  }

  /// Gibt die Personen-Objekte aller Mitfahrer in der ermittelten Abhol-Reihenfolge zurück
  List<Person> getMitfahrer(List<Person> allePersonen) {
    final result = <Person>[];
    for (final id in mitfahrerIds) {
      for (final p in allePersonen) {
        if (p.id == id) {
          result.add(p);
          break;
        }
      }
    }
    return result;
  }

  /// Gibt alle Teilnehmer als Personen-Objekte zurück (Fahrer zuerst, danach Mitfahrer in Abhol-Reihenfolge)
  List<Person> getTeilnehmer(List<Person> allePersonen) {
    final result = <Person>[];
    final fahrer = getFahrer(allePersonen);
    if (fahrer != null) {
      result.add(fahrer);
    }
    result.addAll(getMitfahrer(allePersonen));
    return result;
  }

  /// Prüft, ob eine Person der Fahrer dieser Fahrgemeinschaft ist
  bool istPersonFahrer(String personId) => personId.isNotEmpty && personId == fahrerId;

  /// Prüft, ob eine Person Mitfahrer dieser Fahrgemeinschaft ist
  bool istPersonMitfahrer(String personId) =>
      personId.isNotEmpty && personId != fahrerId && teilnehmerIds.contains(personId);

  /// Gibt die abgelegte Monatsabrechnung für den Monat (Notation MM/JJJJ) zurück
  MonatsAbrechnung? getAbrechnungForMonat(String monat) {
    final parsed = parseMonatJahr(monat);
    final normalized =
        parsed != null ? formatMonatJahr(parsed.monat, parsed.jahr) : monat.trim();
    for (final a in monatsAbrechnungen) {
      if (a.monatFormatted == normalized ||
          a.monat == normalized ||
          (parsed != null && a.monatZahl == parsed.monat && a.jahr == parsed.jahr)) {
        return a;
      }
    }
    return null;
  }

  /// Gibt die Monatsabrechnung für den letzten abgeschlossenen Monat zurück (falls vorhanden),
  /// ansonsten die aktuellste abgelegte Monatsabrechnung.
  MonatsAbrechnung? get aktuelleAbrechnung {
    final lastCompleted = getAbrechnungForMonat(lastCompletedMonatJahr());
    if (lastCompleted != null) return lastCompleted;
    return monatsAbrechnungen.isNotEmpty ? monatsAbrechnungen.first : null;
  }

  /// Entfernt alle Monatsabrechnungen, die ganz oder teilweise in der Zukunft liegen.
  Fahrgemeinschaft withoutFutureAbrechnungen({DateTime? now}) {
    final filtered = monatsAbrechnungen
        .where((a) => a.istVollstaendigInVergangenheit(now: now))
        .toList();
    if (filtered.length == monatsAbrechnungen.length) return this;
    return copyWith(monatsAbrechnungen: filtered);
  }

  /// Prüft, ob der angegebene Monat (1..12, jahr) ganz oder teilweise innerhalb des
  /// Gültigkeitszeitraums (datumVon..datumBis) der Fahrgemeinschaft liegt.
  bool isMonatInGueltigkeitszeitraum(int monat, int jahr) {
    final monthStart = DateTime(jahr, monat, 1);
    final monthEnd = DateTime(jahr, monat + 1, 0);

    final fgStartRaw = parseDate(datumVon);
    final fgEndRaw = parseDate(datumBis);
    final fgStart = fgStartRaw != null
        ? DateTime(fgStartRaw.year, fgStartRaw.month, fgStartRaw.day)
        : null;
    final fgEnd = fgEndRaw != null
        ? DateTime(fgEndRaw.year, fgEndRaw.month, fgEndRaw.day)
        : null;

    if (fgStart != null && monthEnd.isBefore(fgStart)) return false;
    if (fgEnd != null && monthStart.isAfter(fgEnd)) return false;
    return true;
  }

  /// Prüft, ob ein Monats-String (MM/JJJJ) innerhalb des Gültigkeitszeitraums liegt.
  bool isMonatStringInGueltigkeitszeitraum(String raw) {
    final parsed = parseMonatJahr(raw);
    if (parsed == null) return false;
    return isMonatInGueltigkeitszeitraum(parsed.monat, parsed.jahr);
  }

  /// Liefert alle vollständig in der Vergangenheit liegenden (abgeschlossenen) Monate (MM/JJJJ),
  /// die innerhalb des Gültigkeitszeitraums (datumVon..datumBis) der Fahrgemeinschaft liegen.
  List<String> getAbgeschlosseneMonateImZeitraum({DateTime? now}) {
    final ref = now ?? DateTime.now();
    final lastCompletedStart = DateTime(ref.year, ref.month - 1, 1);

    final fgStartRaw = parseDate(datumVon);
    final fgEndRaw = parseDate(datumBis);

    if (fgStartRaw == null) {
      final lastTuple = lastCompletedMonatJahrTuple(now: ref);
      if (isMonatInGueltigkeitszeitraum(lastTuple.monat, lastTuple.jahr)) {
        return [formatMonatJahr(lastTuple.monat, lastTuple.jahr)];
      }
      return const [];
    }

    final startMonth = DateTime(fgStartRaw.year, fgStartRaw.month, 1);
    final fgEndMonth = fgEndRaw != null
        ? DateTime(fgEndRaw.year, fgEndRaw.month, 1)
        : lastCompletedStart;
    final effectiveEndMonth = fgEndMonth.isBefore(lastCompletedStart)
        ? fgEndMonth
        : lastCompletedStart;

    if (startMonth.isAfter(effectiveEndMonth)) {
      return const [];
    }

    final result = <String>[];
    var cursor = startMonth;
    int guard = 0;
    while (!cursor.isAfter(effectiveEndMonth) && guard < 120) {
      if (isMonatVollstaendigInVergangenheit(cursor.month, cursor.year, now: ref) &&
          isMonatInGueltigkeitszeitraum(cursor.month, cursor.year)) {
        result.add(formatMonatJahr(cursor.month, cursor.year));
      }
      cursor = DateTime(cursor.year, cursor.month + 1, 1);
      guard++;
    }
    return result;
  }

  /// Gibt eine Kopie der Fahrgemeinschaft mit aktualisierter/hinzugefügter Monatsabrechnung zurück
  Fahrgemeinschaft withUpdatedAbrechnung(MonatsAbrechnung abrechnung) {
    final updatedList = <MonatsAbrechnung>[
      ...monatsAbrechnungen.where(
        (a) =>
            a.monatFormatted != abrechnung.monatFormatted &&
            !(a.monatZahl == abrechnung.monatZahl && a.jahr == abrechnung.jahr),
      ),
      abrechnung,
    ];
    return copyWith(monatsAbrechnungen: updatedList);
  }

  /// Formatiert Monat und Jahr in die Notation MM/JJJJ (z. B. 11/2026)
  static String formatMonatJahr(int monat, int jahr) {
    return '${monat.toString().padLeft(2, '0')}/$jahr';
  }

  /// Aktueller Monat in der Notation MM/JJJJ
  static String get currentMonatJahr {
    final now = DateTime.now();
    return formatMonatJahr(now.month, now.year);
  }

  /// Letzter vollständig abgeschlossener Monat als (monat, jahr)
  static ({int monat, int jahr}) lastCompletedMonatJahrTuple({DateTime? now}) {
    final ref = now ?? DateTime.now();
    final prev = DateTime(ref.year, ref.month - 1, 1);
    return (monat: prev.month, jahr: prev.year);
  }

  /// Letzter vollständig abgeschlossener Monat in der Notation MM/JJJJ (z. B. 10/2026 im Nov. 2026)
  static String lastCompletedMonatJahr({DateTime? now}) {
    final t = lastCompletedMonatJahrTuple(now: now);
    return formatMonatJahr(t.monat, t.jahr);
  }

  /// Prüft, ob der Monat (monat 1..12, jahr) vollständig in der Vergangenheit liegt
  /// (also strikt vor dem aktuellen Kalendermonat).
  static bool isMonatVollstaendigInVergangenheit(int monat, int jahr, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    return jahr < ref.year || (jahr == ref.year && monat < ref.month);
  }

  /// Prüft, ob ein Monats-String (MM/JJJJ) vollständig in der Vergangenheit liegt.
  static bool isMonatStringVollstaendigInVergangenheit(String raw, {DateTime? now}) {
    final parsed = parseMonatJahr(raw);
    if (parsed == null) return false;
    return isMonatVollstaendigInVergangenheit(parsed.monat, parsed.jahr, now: now);
  }

  /// Prüft, ob der Monat (monat 1..12, jahr) ganz oder teilweise in der Zukunft liegt
  /// (aktueller Kalendermonat oder später).
  static bool isMonatGanzOderTeilweiseInZukunft(int monat, int jahr, {DateTime? now}) {
    return !isMonatVollstaendigInVergangenheit(monat, jahr, now: now);
  }

  /// Prüft, ob ein Monats-String (MM/JJJJ) ganz oder teilweise in der Zukunft liegt.
  static bool isMonatStringGanzOderTeilweiseInZukunft(String raw, {DateTime? now}) {
    final parsed = parseMonatJahr(raw);
    if (parsed == null) return false;
    return isMonatGanzOderTeilweiseInZukunft(parsed.monat, parsed.jahr, now: now);
  }

  /// Parst einen Monats-String strikt in der Notation MM/JJJJ (auch MM.JJJJ oder MM-JJJJ)
  static ({int monat, int jahr})? parseStrictMonatJahr(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    final regex = RegExp(r'^(\d{1,2})\s*[\/.\-]\s*(\d{4})$');
    final match = regex.firstMatch(clean);
    if (match == null) return null;
    final m = int.tryParse(match.group(1)!);
    final y = int.tryParse(match.group(2)!);
    if (m == null || y == null || m < 1 || m > 12 || y < 1900 || y > 2200) {
      return null;
    }
    return (monat: m, jahr: y);
  }

  /// Parst einen Monats-String in der Notation MM/JJJJ (z. B. "11/2026" oder "5/2026")
  /// sowie vollständige Datumsangaben (z. B. "01.11.2026", ISO-Datum oder JS-Date-String)
  /// und extrahiert Monat und Jahr.
  static ({int monat, int jahr})? parseMonatJahr(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;

    final strict = parseStrictMonatJahr(clean);
    if (strict != null) return strict;

    // JJJJ-MM oder JJJJ/MM
    final ymRegex = RegExp(r'^(\d{4})\s*[\/.\-]\s*(\d{1,2})$');
    final ymMatch = ymRegex.firstMatch(clean);
    if (ymMatch != null) {
      final y = int.tryParse(ymMatch.group(1)!);
      final m = int.tryParse(ymMatch.group(2)!);
      if (m != null && y != null && m >= 1 && m <= 12 && y >= 1900 && y <= 2200) {
        return (monat: m, jahr: y);
      }
    }

    // Vollständiges Datum mit Schrägstrichen (z. B. TT/MM/JJJJ oder MM/TT/JJJJ)
    final slashDateRegex = RegExp(r'^(\d{1,2})\/(\d{1,2})\/(\d{4})$');
    final slashMatch = slashDateRegex.firstMatch(clean);
    if (slashMatch != null) {
      final p1 = int.tryParse(slashMatch.group(1)!);
      final p2 = int.tryParse(slashMatch.group(2)!);
      final y = int.tryParse(slashMatch.group(3)!);
      if (p1 != null && p2 != null && y != null && y >= 1900 && y <= 2200) {
        final m = (p2 >= 1 && p2 <= 12) ? p2 : (p1 >= 1 && p1 <= 12 ? p1 : null);
        if (m != null) {
          return (monat: m, jahr: y);
        }
      }
    }

    // Vollständiges Datum (TT.MM.JJJJ, ISO YYYY-MM-DD..., JS-Date-String aus Google Sheets)
    final parsedDate = parseDate(clean);
    if (parsedDate != null && parsedDate.year >= 1900 && parsedDate.year <= 2200) {
      return (monat: parsedDate.month, jahr: parsedDate.year);
    }

    return null;
  }

  /// Formatiert einen beliebigen Monats- oder Datums-String für die UI-Anzeige
  /// in der Notation MM/JJJJ (z. B. "11/2026").
  static String formatMonatJahrDisplay(String raw) {
    final parsed = parseMonatJahr(raw);
    if (parsed != null) {
      return formatMonatJahr(parsed.monat, parsed.jahr);
    }
    return raw.trim();
  }

  /// Berechnet das Datum des Ostersonntags für ein Jahr (Gauß/Meeus-Algorithmus)
  static DateTime calculateEasterSunday(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31;
    final day = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime(year, month, day);
  }

  /// Liefert alle gesetzlichen Feiertage für ein bestimmtes Jahr (Datum -> Name des Feiertags)
  static Map<DateTime, String> getFeiertageForYear(int year) {
    final easter = calculateEasterSunday(year);
    DateTime addDays(DateTime base, int days) =>
        DateTime(base.year, base.month, base.day + days);

    return {
      DateTime(year, 1, 1): 'Neujahr',
      addDays(easter, -2): 'Karfreitag',
      addDays(easter, 1): 'Ostermontag',
      DateTime(year, 5, 1): 'Tag der Arbeit',
      addDays(easter, 39): 'Christi Himmelfahrt',
      addDays(easter, 50): 'Pfingstmontag',
      DateTime(year, 10, 3): 'Tag der Deutschen Einheit',
      DateTime(year, 12, 25): '1. Weihnachtsfeiertag',
      DateTime(year, 12, 26): '2. Weihnachtsfeiertag',
    };
  }

  /// Ermittelt für den angegebenen Monat (MM/JJJJ) unter Berücksichtigung von
  /// Beginn-Datum (`datumVon`) und Ende-Datum (`datumBis`) der Fahrgemeinschaft
  /// Zählt für ein beliebiges Datumsintervall [start..end] (inklusive) die Fahrttage (Mo–Fr ohne Feiertage).
  static ({
    int anzahlFahrttage,
    int anzahlFeiertageWerktags,
    List<String> feiertageListe,
    String zeitraumVon,
    String zeitraumBis,
  }) calculateFahrttageInZeitraum(DateTime start, DateTime end) {
    final normStart = DateTime(start.year, start.month, start.day);
    final normEnd = DateTime(end.year, end.month, end.day);
    String fmtDate(DateTime dt) =>
        '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';

    if (normStart.isAfter(normEnd)) {
      return (
        anzahlFahrttage: 0,
        anzahlFeiertageWerktags: 0,
        feiertageListe: const <String>[],
        zeitraumVon: fmtDate(normStart),
        zeitraumBis: fmtDate(normEnd),
      );
    }

    final feiertageCache = <int, Map<DateTime, String>>{};
    int fahrttage = 0;
    int feiertageWerktags = 0;
    final feiertageNamen = <String>[];

    for (var d = normStart; !d.isAfter(normEnd); d = DateTime(d.year, d.month, d.day + 1)) {
      if (d.weekday >= DateTime.monday && d.weekday <= DateTime.friday) {
        final normalizedDay = DateTime(d.year, d.month, d.day);
        final feiertage = feiertageCache.putIfAbsent(d.year, () => getFeiertageForYear(d.year));
        final feiertagName = feiertage[normalizedDay];
        if (feiertagName != null) {
          feiertageWerktags++;
          feiertageNamen.add('${fmtDate(normalizedDay)} ($feiertagName)');
        } else {
          fahrttage++;
        }
      }
    }

    return (
      anzahlFahrttage: fahrttage,
      anzahlFeiertageWerktags: feiertageWerktags,
      feiertageListe: feiertageNamen,
      zeitraumVon: fmtDate(normStart),
      zeitraumBis: fmtDate(normEnd),
    );
  }

  /// die Anzahl der Fahrttage (Montag–Freitag ohne Feiertage).
  ({
    int anzahlFahrttage,
    int anzahlFeiertageWerktags,
    List<String> feiertageListe,
    String zeitraumVon,
    String zeitraumBis,
  }) calculateFahrttageInMonat(int monat, int jahr) {
    final monthStart = DateTime(jahr, monat, 1);
    final monthEnd = DateTime(jahr, monat + 1, 0);

    final fgStartRaw = parseDate(datumVon);
    final fgEndRaw = parseDate(datumBis);

    final fgStart = fgStartRaw != null
        ? DateTime(fgStartRaw.year, fgStartRaw.month, fgStartRaw.day)
        : null;
    final fgEnd = fgEndRaw != null
        ? DateTime(fgEndRaw.year, fgEndRaw.month, fgEndRaw.day)
        : null;

    final effectiveStart =
        (fgStart != null && fgStart.isAfter(monthStart)) ? fgStart : monthStart;
    final effectiveEnd =
        (fgEnd != null && fgEnd.isBefore(monthEnd)) ? fgEnd : monthEnd;

    String fmtDate(DateTime dt) =>
        '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';

    if (effectiveStart.isAfter(effectiveEnd)) {
      return (
        anzahlFahrttage: 0,
        anzahlFeiertageWerktags: 0,
        feiertageListe: const <String>[],
        zeitraumVon: fmtDate(monthStart),
        zeitraumBis: fmtDate(monthEnd),
      );
    }

    return calculateFahrttageInZeitraum(effectiveStart, effectiveEnd);
  }

  /// Berechnet die Monatsabrechnung für den angegebenen Monat (Notation MM/JJJJ)
  /// unter vollständiger Berücksichtigung der zeitlichen Zugehörigkeit aller Teilnehmer,
  /// eventueller Fahrerwechsel sowie zeitlich abgegrenzter optimaler Fahrstrecken ('Fahrstrecken'):
  /// - 5 Tage pro Woche (Montag–Freitag), an Feiertagen wird nicht gefahren.
  /// - Zerlegt den Monat automatisch in die jeweils gültigen Teilzeiträume (Fahrstrecken).
  /// - Summiert Fahrer-Vergütung (auch getrennt pro Fahrer bei Fahrerwechsel) und
  ///   Mitfahrer-Anteile (inkl. individueller Fahrttage je Mitfahrer) über alle Teilzeiträume.
  MonatsAbrechnung calculateMonatsAbrechnung({
    required String monat,
    required List<Person> allePersonen,
    double? letzteStreckeFallbackKm,
  }) {
    final parsedMonat = parseMonatJahr(monat);
    final now = DateTime.now();
    final mZahl = parsedMonat?.monat ?? now.month;
    final jahrZahl = parsedMonat?.jahr ?? now.year;
    final normalizedMonat = formatMonatJahr(mZahl, jahrZahl);

    final monthStart = DateTime(jahrZahl, mZahl, 1);
    final monthEnd = DateTime(jahrZahl, mZahl + 1, 0);
    final fgStart = parseDate(datumVon);
    final fgEnd = parseDate(datumBis);
    final effectiveMonthStart =
        (fgStart != null && fgStart.isAfter(monthStart)) ? fgStart : monthStart;
    final effectiveMonthEnd =
        (fgEnd != null && fgEnd.isBefore(monthEnd)) ? fgEnd : monthEnd;

    final fahrttageInfo = calculateFahrttageInMonat(mZahl, jahrZahl);

    final personById = <String, Person>{
      for (final p in allePersonen) p.id: p,
    };

    // Relevante Fahrstrecken bestimmen:
    // Wenn explizite zeitliche Fahrstrecken vorliegen, diese verwenden;
    // falls nicht, prüfen ob zeitlich abgegrenzte Teilnehmer existieren -> daraus Zeitscheiben ableiten;
    // ansonsten Legacy-Fallback (1 Strecke über gesamten FG-Zeitraum).
    List<FahrstreckeZeitraum> candidateStrecken;
    if (fahrstrecken.isNotEmpty) {
      candidateStrecken = fahrstrecken;
    } else {
      final hasTemporalOverrides = teilnehmerListe.any((t) =>
              (t.datumVonFormatted.isNotEmpty && t.datumVonFormatted != datumVonFormatted) ||
              (t.datumBisFormatted.isNotEmpty && t.datumBisFormatted != datumBisFormatted)) ||
          hatMehrereFahrer;
      if (hasTemporalOverrides) {
        candidateStrecken = generateFahrstreckenPlan(allePersonen).strecken;
      } else {
        candidateStrecken = effektiveFahrstrecken;
      }
    }

    if (effectiveMonthStart.isAfter(effectiveMonthEnd) || candidateStrecken.isEmpty) {
      final fahrer = getFahrer(allePersonen);
      return MonatsAbrechnung(
        monat: normalizedMonat,
        monatZahl: mZahl,
        jahr: jahrZahl,
        zeitraumVon: fahrttageInfo.zeitraumVon,
        zeitraumBis: fahrttageInfo.zeitraumBis,
        anzahlFahrttage: fahrttageInfo.anzahlFahrttage,
        anzahlFeiertageWerktags: fahrttageInfo.anzahlFeiertageWerktags,
        feiertageListe: fahrttageInfo.feiertageListe,
        fahrerId: fahrerId,
        fahrerName: fahrer?.fullName ?? '',
        kostenProKm: fahrer?.kostenProKm ?? 0.0,
        verguetungsStreckeKmEinfach: 0.0,
        verguetungsStreckeKmHinUndRueckTag: 0.0,
        verguetungFahrerProTag: 0.0,
        gesamtKosten: 0.0,
        fahrerAufteilung: const [],
        mitfahrerAufteilung: const [],
        streckenDetails: const [],
        teilzeitraeume: const [],
        berechnetAm: DateTime.now().toIso8601String(),
      );
    }

    final teilzeitraeume = <TeilzeitraumAbrechnung>[];
    final allStreckenDetails = <AbrechnungsStreckeInfo>[];

    // Akkumulatoren über alle Teilzeiträume im Monat
    final fahrerTageAcc = <String, int>{};
    final fahrerKostenAcc = <String, double>{};
    final fahrerKostenProKmAcc = <String, double>{};
    final fahrerNameAcc = <String, String>{};
    final fahrerOrder = <String>[];

    final mitfahrerTageAcc = <String, int>{};
    final mitfahrerKostenAcc = <String, double>{};
    final mitfahrerNameAcc = <String, String>{};
    final mitfahrerOrder = <String>[];

    int totalBillableFahrttage = 0;
    double totalKostenMonat = 0.0;
    double weightedKmEinfach = 0.0;
    int streckeGlobalNr = 0;

    for (final fs in candidateStrecken) {
      final fsStart = parseDate(fs.datumVon) ?? effectiveMonthStart;
      final fsEnd = parseDate(fs.datumBis) ?? effectiveMonthEnd;
      final sliceStart =
          fsStart.isAfter(effectiveMonthStart) ? fsStart : effectiveMonthStart;
      final sliceEnd = fsEnd.isBefore(effectiveMonthEnd) ? fsEnd : effectiveMonthEnd;
      if (sliceStart.isAfter(sliceEnd)) continue;

      final sliceDaysInfo = calculateFahrttageInZeitraum(sliceStart, sliceEnd);
      final sliceFahrttage = sliceDaysInfo.anzahlFahrttage;

      final sliceFahrer = personById[fs.fahrerId];
      final sliceKostenProKm = sliceFahrer?.kostenProKm ?? 0.0;
      final sliceFahrerName = sliceFahrer?.fullName ??
          (fs.fahrerName.isNotEmpty ? fs.fahrerName : fs.fahrerId);

      // Aktive Mitfahrer in der optimalen Abhol-Reihenfolge dieser Fahrstrecke auflösen
      final sliceMitfahrerList = <Person>[];
      if (fs.mitfahrerRouten.isNotEmpty) {
        final sortedRouten = List<MitfahrerRouteInfo>.from(fs.mitfahrerRouten)
          ..sort((a, b) => a.reihenfolge.compareTo(b.reihenfolge));
        for (final r in sortedRouten) {
          final p = personById[r.mitfahrerId];
          if (p != null && p.id != fs.fahrerId && !sliceMitfahrerList.any((x) => x.id == p.id)) {
            sliceMitfahrerList.add(p);
          }
        }
      } else {
        // Fallback: aktive Mitfahrer aus teilnehmerListe am Stichtag sliceStart
        for (final t in teilnehmerListe) {
          if (!t.istFahrer &&
              t.personId != fs.fahrerId &&
              t.istAktivAm(sliceStart, fgStart: fgStart, fgEnd: fgEnd)) {
            final p = personById[t.personId];
            if (p != null && !sliceMitfahrerList.any((x) => x.id == p.id)) {
              sliceMitfahrerList.add(p);
            }
          }
        }
      }

      if (sliceFahrer == null || sliceMitfahrerList.isEmpty) {
        // Teilzeitraum ohne Fahrer oder ohne Mitfahrer -> 0 € Kosten
        teilzeitraeume.add(
          TeilzeitraumAbrechnung(
            fahrstreckeId: fs.id,
            zeitraumVon: sliceDaysInfo.zeitraumVon,
            zeitraumBis: sliceDaysInfo.zeitraumBis,
            grund: fs.grund,
            anzahlFahrttage: sliceFahrttage,
            anzahlFeiertageWerktags: sliceDaysInfo.anzahlFeiertageWerktags,
            feiertageListe: sliceDaysInfo.feiertageListe,
            fahrerId: fs.fahrerId,
            fahrerName: sliceFahrerName,
            kostenProKm: sliceKostenProKm,
            verguetungsStreckeKmEinfach: 0.0,
            verguetungsStreckeKmHinUndRueckTag: 0.0,
            verguetungFahrerProTag: 0.0,
            gesamtKosten: 0.0,
            mitfahrerAufteilung: const [],
            streckenDetails: const [],
          ),
        );
        continue;
      }

      final sliceMitfahrerTagEinfach = <String, double>{
        for (final m in sliceMitfahrerList) m.id: 0.0,
      };
      final sliceMitfahrerTagHinUndRueck = <String, double>{
        for (final m in sliceMitfahrerList) m.id: 0.0,
      };

      final sliceStreckenDetails = <AbrechnungsStreckeInfo>[];
      double sliceSumKmEinfach = 0.0;
      double sliceSumVerguetungFahrerTag = 0.0;

      for (int i = 0; i < sliceMitfahrerList.length; i++) {
        final startMitfahrer = sliceMitfahrerList[i];
        final startAdr = startMitfahrer.getAdresseForDate(sliceStart);
        final isLastMitfahrer = i == sliceMitfahrerList.length - 1;
        final anzahlMitfahrendeAufStrecke = i + 1;
        final mitfahrendeAufStrecke =
            sliceMitfahrerList.sublist(0, anzahlMitfahrendeAufStrecke);

        double streckeKm = 0.0;
        String nachPersonId = '';
        String nachLabel = 'Arbeitsplatz';
        String nachAdresse = '';

        if (!isLastMitfahrer) {
          final nextMitfahrer = sliceMitfahrerList[i + 1];
          final nextAdr = nextMitfahrer.getAdresseForDate(sliceStart);
          final routeInfoToNext = fs.getRouteInfoForMitfahrer(nextMitfahrer.id) ??
              getRouteInfoForMitfahrer(nextMitfahrer.id);
          streckeKm = routeInfoToNext?.entfernungKm ?? 0.0;
          nachPersonId = nextMitfahrer.id;
          nachLabel = nextMitfahrer.fullName;
          nachAdresse =
              routeInfoToNext != null && routeInfoToNext.nachAdresse.isNotEmpty
                  ? routeInfoToNext.nachAdresse
                  : nextAdr.adresse;
        } else {
          // Strecke vom letzten Mitfahrer zum Arbeitsplatz
          nachLabel = 'Arbeitsplatz';
          final fahrerAdr = sliceFahrer.getAdresseForDate(sliceStart);
          nachAdresse = fs.zielAdresse.isNotEmpty
              ? fs.zielAdresse
              : (startAdr.arbeitsplatzAdresse.isNotEmpty
                  ? startAdr.arbeitsplatzAdresse
                  : fahrerAdr.arbeitsplatzAdresse);
          if (fs.letzteEtappeArbeitsplatzKm > 0) {
            streckeKm = fs.letzteEtappeArbeitsplatzKm;
          } else if (startAdr.entfernungWohnortArbeitsplatz > 0) {
            streckeKm = startAdr.entfernungWohnortArbeitsplatz;
          } else if (letzteStreckeFallbackKm != null && letzteStreckeFallbackKm > 0) {
            streckeKm = letzteStreckeFallbackKm;
          } else if (fs.gesamtEntfernungKm != null && fs.gesamtEntfernungKm! > 0) {
            final sumPickups = fs.mitfahrerRouten
                .fold<double>(0.0, (sum, r) => sum + r.entfernungKm);
            final rest = fs.gesamtEntfernungKm! - sumPickups;
            if (rest > 0) {
              streckeKm = (rest * 10).roundToDouble() / 10.0;
            }
          }
        }

        final verguetungEinfach = sliceKostenProKm * streckeKm;
        final verguetungHinUndRueckTag = verguetungEinfach * 2.0;
        final verguetungSlice = verguetungHinUndRueckTag * sliceFahrttage;

        final proMitfahrerEinfach = anzahlMitfahrendeAufStrecke > 0
            ? (verguetungEinfach / anzahlMitfahrendeAufStrecke)
            : 0.0;
        final proMitfahrerHinUndRueckTag = proMitfahrerEinfach * 2.0;
        final proMitfahrerSlice = proMitfahrerHinUndRueckTag * sliceFahrttage;

        sliceSumKmEinfach += streckeKm;
        sliceSumVerguetungFahrerTag += verguetungHinUndRueckTag;

        for (final mf in mitfahrendeAufStrecke) {
          sliceMitfahrerTagEinfach[mf.id] =
              (sliceMitfahrerTagEinfach[mf.id] ?? 0.0) + proMitfahrerEinfach;
          sliceMitfahrerTagHinUndRueck[mf.id] =
              (sliceMitfahrerTagHinUndRueck[mf.id] ?? 0.0) + proMitfahrerHinUndRueckTag;
        }

        streckeGlobalNr++;
        final streckeInfo = AbrechnungsStreckeInfo(
          streckeNr: streckeGlobalNr,
          zeitraumVon: sliceDaysInfo.zeitraumVon,
          zeitraumBis: sliceDaysInfo.zeitraumBis,
          anzahlFahrttage: sliceFahrttage,
          fahrerName: sliceFahrerName,
          vonPersonId: startMitfahrer.id,
          vonPersonName: startMitfahrer.fullName,
          vonAdresse: startAdr.adresse,
          nachPersonId: nachPersonId,
          nachLabel: nachLabel,
          nachAdresse: nachAdresse,
          nachIstArbeitsplatz: isLastMitfahrer,
          entfernungKm: (streckeKm * 10).roundToDouble() / 10.0,
          kostenProKm: sliceKostenProKm,
          anzahlMitfahrende: anzahlMitfahrendeAufStrecke,
          mitfahrendeIds: mitfahrendeAufStrecke.map((m) => m.id).toList(),
          mitfahrendeNamen: mitfahrendeAufStrecke.map((m) => m.fullName).toList(),
          verguetungFahrerEinfach: verguetungEinfach,
          verguetungFahrerHinUndRueckTag: verguetungHinUndRueckTag,
          verguetungFahrerMonat: verguetungSlice,
          kostenProMitfahrerEinfach: proMitfahrerEinfach,
          kostenProMitfahrerHinUndRueckTag: proMitfahrerHinUndRueckTag,
          kostenProMitfahrerMonat: proMitfahrerSlice,
        );
        sliceStreckenDetails.add(streckeInfo);
        allStreckenDetails.add(streckeInfo);
      }

      final sliceMitfahrerAufteilung = <MitfahrerAbrechnungInfo>[];
      for (int i = 0; i < sliceMitfahrerList.length; i++) {
        final m = sliceMitfahrerList[i];
        final tagEinfach = sliceMitfahrerTagEinfach[m.id] ?? 0.0;
        final tagHinUndRueck = sliceMitfahrerTagHinUndRueck[m.id] ?? 0.0;
        final sliceBetrag = tagHinUndRueck * sliceFahrttage;

        sliceMitfahrerAufteilung.add(
          MitfahrerAbrechnungInfo(
            mitfahrerId: m.id,
            mitfahrerName: m.fullName,
            reihenfolge: i + 1,
            anzahlFahrttage: sliceFahrttage,
            kostenProTagEinfach: tagEinfach,
            kostenProTagHinUndRueck: tagHinUndRueck,
            gesamtKostenMonat: sliceBetrag,
          ),
        );

        if (!mitfahrerOrder.contains(m.id)) {
          mitfahrerOrder.add(m.id);
        }
        mitfahrerNameAcc[m.id] = m.fullName;
        mitfahrerTageAcc[m.id] = (mitfahrerTageAcc[m.id] ?? 0) + sliceFahrttage;
        mitfahrerKostenAcc[m.id] = (mitfahrerKostenAcc[m.id] ?? 0.0) + sliceBetrag;
      }

      final sliceGesamtKosten = sliceSumVerguetungFahrerTag * sliceFahrttage;
      totalBillableFahrttage += sliceFahrttage;
      totalKostenMonat += sliceGesamtKosten;
      weightedKmEinfach += sliceSumKmEinfach * sliceFahrttage;

      if (!fahrerOrder.contains(sliceFahrer.id)) {
        fahrerOrder.add(sliceFahrer.id);
      }
      fahrerNameAcc[sliceFahrer.id] = sliceFahrerName;
      fahrerKostenProKmAcc[sliceFahrer.id] = sliceKostenProKm;
      fahrerTageAcc[sliceFahrer.id] =
          (fahrerTageAcc[sliceFahrer.id] ?? 0) + sliceFahrttage;
      fahrerKostenAcc[sliceFahrer.id] =
          (fahrerKostenAcc[sliceFahrer.id] ?? 0.0) + sliceGesamtKosten;

      teilzeitraeume.add(
        TeilzeitraumAbrechnung(
          fahrstreckeId: fs.id,
          zeitraumVon: sliceDaysInfo.zeitraumVon,
          zeitraumBis: sliceDaysInfo.zeitraumBis,
          grund: fs.grund,
          anzahlFahrttage: sliceFahrttage,
          anzahlFeiertageWerktags: sliceDaysInfo.anzahlFeiertageWerktags,
          feiertageListe: sliceDaysInfo.feiertageListe,
          fahrerId: sliceFahrer.id,
          fahrerName: sliceFahrerName,
          kostenProKm: sliceKostenProKm,
          verguetungsStreckeKmEinfach: (sliceSumKmEinfach * 10).roundToDouble() / 10.0,
          verguetungsStreckeKmHinUndRueckTag:
              (sliceSumKmEinfach * 2.0 * 10).roundToDouble() / 10.0,
          verguetungFahrerProTag: sliceSumVerguetungFahrerTag,
          gesamtKosten: sliceGesamtKosten,
          mitfahrerAufteilung: sliceMitfahrerAufteilung,
          streckenDetails: sliceStreckenDetails,
        ),
      );
    }

    // Aggregierte Fahrer-Aufteilung
    final fahrerAufteilung = fahrerOrder
        .map(
          (fId) => FahrerAbrechnungInfo(
            fahrerId: fId,
            fahrerName: fahrerNameAcc[fId] ?? '',
            anzahlFahrttage: fahrerTageAcc[fId] ?? 0,
            kostenProKm: fahrerKostenProKmAcc[fId] ?? 0.0,
            gesamtVerguetungMonat: fahrerKostenAcc[fId] ?? 0.0,
          ),
        )
        .toList();

    // Aggregierte Mitfahrer-Aufteilung (mit individuellen Fahrttagen pro Mitfahrer!)
    final mitfahrerAufteilung = <MitfahrerAbrechnungInfo>[];
    for (int i = 0; i < mitfahrerOrder.length; i++) {
      final mId = mitfahrerOrder[i];
      final mTage = mitfahrerTageAcc[mId] ?? 0;
      final mGesamt = mitfahrerKostenAcc[mId] ?? 0.0;
      final mTagHinUndRueck = mTage > 0 ? (mGesamt / mTage) : 0.0;
      final mTagEinfach = mTagHinUndRueck / 2.0;
      mitfahrerAufteilung.add(
        MitfahrerAbrechnungInfo(
          mitfahrerId: mId,
          mitfahrerName: mitfahrerNameAcc[mId] ?? '',
          reihenfolge: i + 1,
          anzahlFahrttage: mTage,
          kostenProTagEinfach: mTagEinfach,
          kostenProTagHinUndRueck: mTagHinUndRueck,
          gesamtKostenMonat: mGesamt,
        ),
      );
    }

    // Gesamtfahrttage: falls nur 1 Teilzeitraum oder alle aktiv, entspricht exakt fahrttageInfo.anzahlFahrttage;
    // falls Zeiträume ohne Mitfahrer enthalten sind, zeigen wir totalBillableFahrttage (sofern > 0, sonst 0)
    final resolvedFahrttage = totalBillableFahrttage > 0
        ? totalBillableFahrttage
        : (teilzeitraeume.length == 1 ? fahrttageInfo.anzahlFahrttage : 0);

    final avgKmEinfach = totalBillableFahrttage > 0
        ? ((weightedKmEinfach / totalBillableFahrttage) * 10).roundToDouble() / 10.0
        : (teilzeitraeume.length == 1
            ? teilzeitraeume.first.verguetungsStreckeKmEinfach
            : 0.0);
    final avgVerguetungTag = totalBillableFahrttage > 0
        ? totalKostenMonat / totalBillableFahrttage
        : (teilzeitraeume.length == 1
            ? teilzeitraeume.first.verguetungFahrerProTag
            : 0.0);

    final resolvedFahrerId = fahrerAufteilung.isNotEmpty
        ? fahrerAufteilung.first.fahrerId
        : fahrerId;
    final resolvedFahrerName = fahrerAufteilung.length > 1
        ? fahrerAufteilung.map((f) => f.fahrerName).join(' / ')
        : (fahrerAufteilung.isNotEmpty
            ? fahrerAufteilung.first.fahrerName
            : (getFahrer(allePersonen)?.fullName ?? ''));
    final resolvedKostenProKm = fahrerAufteilung.isNotEmpty
        ? fahrerAufteilung.first.kostenProKm
        : (getFahrer(allePersonen)?.kostenProKm ?? 0.0);

    return MonatsAbrechnung(
      monat: normalizedMonat,
      monatZahl: mZahl,
      jahr: jahrZahl,
      zeitraumVon: fahrttageInfo.zeitraumVon,
      zeitraumBis: fahrttageInfo.zeitraumBis,
      anzahlFahrttage: resolvedFahrttage,
      anzahlFeiertageWerktags: fahrttageInfo.anzahlFeiertageWerktags,
      feiertageListe: fahrttageInfo.feiertageListe,
      fahrerId: resolvedFahrerId,
      fahrerName: resolvedFahrerName,
      kostenProKm: resolvedKostenProKm,
      verguetungsStreckeKmEinfach: avgKmEinfach,
      verguetungsStreckeKmHinUndRueckTag: (avgKmEinfach * 2.0 * 10).roundToDouble() / 10.0,
      verguetungFahrerProTag: avgVerguetungTag,
      gesamtKosten: totalKostenMonat,
      fahrerAufteilung: fahrerAufteilung,
      mitfahrerAufteilung: mitfahrerAufteilung,
      streckenDetails: allStreckenDetails,
      teilzeitraeume: teilzeitraeume,
      berechnetAm: DateTime.now().toIso8601String(),
    );
  }

  String get datumVonFormatted => formatDateString(datumVon);
  String get datumBisFormatted => formatDateString(datumBis);

  String get zeitraumFormatted {
    final von = datumVonFormatted;
    final bis = datumBisFormatted;
    if (von.isEmpty && bis.isEmpty) return 'Kein Zeitraum angegeben';
    if (von.isNotEmpty && bis.isNotEmpty) return '$von – $bis';
    return von.isNotEmpty ? 'ab $von' : 'bis $bis';
  }

  static const Map<String, int> _englishMonthMap = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  static DateTime? _parseJsDateString(String clean) {
    // z. B. "Sun Nov 01 2026 00:00:00 GMT+0100 (Central European Standard Time)"
    final jsRegex = RegExp(
      r'^(?:(?:Mon|Tue|Wed|Thu|Fri|Sat|Sun)\s+)?(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\s+(\d{1,2})\s+(\d{4})\b',
      caseSensitive: false,
    );
    final jsMatch = jsRegex.firstMatch(clean);
    if (jsMatch != null) {
      final month = _englishMonthMap[jsMatch.group(1)!.toLowerCase()];
      final day = int.tryParse(jsMatch.group(2)!);
      final year = int.tryParse(jsMatch.group(3)!);
      if (month != null && day != null && year != null) {
        return DateTime(year, month, day);
      }
    }
    return null;
  }

  static String formatDateString(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '';
    final dt = parseDate(clean);
    if (dt != null) {
      return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
    }
    return clean;
  }

  static DateTime? parseDate(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    final deRegex = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$');
    final deMatch = deRegex.firstMatch(clean);
    if (deMatch != null) {
      final day = int.tryParse(deMatch.group(1)!);
      final month = int.tryParse(deMatch.group(2)!);
      final year = int.tryParse(deMatch.group(3)!);
      if (day != null && month != null && year != null) {
        return DateTime(year, month, day);
      }
    }
    final jsDate = _parseJsDateString(clean);
    if (jsDate != null) return jsDate;
    final isoParsed = DateTime.tryParse(clean);
    if (isoParsed != null) {
      return clean.contains('T') ? isoParsed.toLocal() : isoParsed;
    }
    return null;
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return [];
      if (trimmed.startsWith('[')) {
        try {
          final List<dynamic> decoded =
              trimmed.split(',').map((s) => s.replaceAll(RegExp(r'[\[\]"]'), '').trim()).toList();
          return decoded.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
        } catch (_) {}
      }
      return trimmed
          .split(RegExp(r'[,;]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return [];
  }

  static List<MitfahrerRouteInfo> _parseRoutenList(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((m) => MitfahrerRouteInfo.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return [];
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((m) => MitfahrerRouteInfo.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {}
    }
    return [];
  }

  static List<FahrstreckeZeitraum> _parseFahrstreckenList(dynamic raw) {
    if (raw == null) return [];
    List<dynamic> list = const [];
    if (raw is List) {
      list = raw;
    } else if (raw is String && raw.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(raw.trim());
        if (decoded is List) list = decoded;
      } catch (_) {}
    }
    if (list.isEmpty) return [];

    final maps = list.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    if (maps.isEmpty) return [];

    // Option-B flache Zeilen (enthalten 'fahrstreckeId' + 'reihenfolge' statt 'mitfahrerRouten')
    final isOptionBSheetRows = maps.first.containsKey('fahrstreckeId') &&
        !maps.first.containsKey('mitfahrerRouten');
    if (isOptionBSheetRows) {
      return FahrstreckeZeitraum.fromSheetRows(maps);
    }

    return maps.map((m) => FahrstreckeZeitraum.fromJson(m)).toList();
  }

  static List<MonatsAbrechnung> _parseAbrechnungenList(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((m) => MonatsAbrechnung.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return [];
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((m) => MonatsAbrechnung.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {}
    }
    return [];
  }

  static double? _parseNullableDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble() > 0 ? raw.toDouble() : null;
    if (raw is String) {
      final val = double.tryParse(raw.trim().replaceAll(',', '.'));
      return (val != null && val > 0) ? val : null;
    }
    return null;
  }

  static int? _parseNullableInt(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.round() > 0 ? raw.round() : null;
    if (raw is String) {
      final val = int.tryParse(raw.trim());
      return (val != null && val > 0) ? val : null;
    }
    return null;
  }

  factory Fahrgemeinschaft.fromJson(Map<String, dynamic> json) {
    var fahrerId = (json['fahrerId'] ?? json['fahrerid'] ?? json['fahrer_id'])
            ?.toString()
            .trim() ??
        '';
    final parsedTeilnehmer = _parseStringList(
      json['teilnehmerIds'] ?? json['teilnehmerids'] ?? json['teilnehmer_ids'],
    );
    final parsedMitfahrer = _parseStringList(
      json['mitfahrerIds'] ?? json['mitfahrerids'] ?? json['mitfahrer_ids'],
    );
    var parsedRouten = _parseRoutenList(
      json['mitfahrerRouten'] ??
          json['mitfahrer_routen'] ??
          json['mitfahrerRouts'] ??
          json['routenInfos'],
    );
    final parsedFahrstrecken = _parseFahrstreckenList(
      json['fahrstrecken'] ?? json['fahrstreckenRows'] ?? json['fahrStrecken'],
    );
    final parsedAbrechnungen = _parseAbrechnungenList(
      json['monatsAbrechnungen'] ??
          json['monatsabrechnungen'] ??
          json['monats_abrechnungen'] ??
          json['abrechnungen'],
    );

    // Falls Teilnehmer-Objekte direkt aus dem eigenen Tabellenblatt 'Teilnehmer' geliefert wurden:
    final rawTeilnehmerSheet = json['teilnehmer'] ?? json['teilnehmerListe'];
    final sheetEntries = <FahrgemeinschaftTeilnehmer>[];
    final sheetMitfahrerIds = <String>[];
    final sheetRouten = <MitfahrerRouteInfo>[];
    if (rawTeilnehmerSheet is List) {
      final entries = rawTeilnehmerSheet
          .whereType<Map>()
          .map((m) => FahrgemeinschaftTeilnehmer.fromJson(Map<String, dynamic>.from(m)))
          .toList()
        ..sort((a, b) {
          if (a.istFahrer && !b.istFahrer) return -1;
          if (!a.istFahrer && b.istFahrer) return 1;
          return a.reihenfolge.compareTo(b.reihenfolge);
        });

      for (final t in entries) {
        if (t.personId.isEmpty) continue;
        sheetEntries.add(t);
        if (t.istFahrer) {
          if (fahrerId.isEmpty) fahrerId = t.personId;
        } else {
          if (!sheetMitfahrerIds.contains(t.personId)) {
            sheetMitfahrerIds.add(t.personId);
          }
          if (t.entfernungKm > 0 ||
              t.zeitdauerMinuten > 0 ||
              t.zeitdauerSekunden > 0 ||
              t.vonPersonId.isNotEmpty ||
              t.vonAdresse.isNotEmpty ||
              t.nachAdresse.isNotEmpty) {
            sheetRouten.add(
              MitfahrerRouteInfo(
                mitfahrerId: t.personId,
                reihenfolge: sheetMitfahrerIds.length,
                vonPersonId: t.vonPersonId,
                vonPersonName: t.vonPersonName,
                vonIstFahrer: t.vonIstFahrer,
                vonAdresse: t.vonAdresse,
                nachAdresse: t.nachAdresse,
                entfernungKm: t.entfernungKm,
                zeitdauerMinuten: t.zeitdauerMinuten,
                zeitdauerSekunden: t.zeitdauerSekunden,
              ),
            );
          }
        }
      }
    }

    if (parsedRouten.isEmpty && sheetRouten.isNotEmpty) {
      parsedRouten = sheetRouten;
    }

    // Wenn mitfahrerIds explizit vorhanden ist, hat dessen Reihenfolge Vorrang vor teilnehmerIds
    final combinedIds = <String>[
      if (fahrerId.isNotEmpty) fahrerId,
      ...parsedMitfahrer,
      ...sheetMitfahrerIds,
      ...parsedTeilnehmer,
    ];

    return Fahrgemeinschaft(
      id: json['id']?.toString() ?? '',
      createdByUserId:
          (json['createdByUserId'] ?? json['createdbyuserid'] ?? json['userId'])?.toString() ?? '',
      createdByUserEmail:
          (json['createdByUserEmail'] ?? json['createdbyuseremail'] ?? json['userEmail'])
                  ?.toString() ??
              '',
      datumVon: (json['datumVon'] ?? json['datumvon'] ?? json['datum_von'])?.toString() ?? '',
      datumBis: (json['datumBis'] ?? json['datumbis'] ?? json['datum_bis'])?.toString() ?? '',
      fahrerId: fahrerId,
      teilnehmerIds: combinedIds,
      teilnehmerListe: sheetEntries,
      fahrstrecken: parsedFahrstrecken,
      mitfahrerRouten: parsedRouten,
      gesamtEntfernungKm: _parseNullableDouble(
        json['gesamtEntfernungKm'] ?? json['gesamtentfernungkm'],
      ),
      gesamtZeitdauerMinuten: _parseNullableInt(
        json['gesamtZeitdauerMinuten'] ?? json['gesamtzeitdauerminuten'],
      ),
      monatsAbrechnungen: parsedAbrechnungen,
      updatedAt: json['updatedAt']?.toString() ?? json['updatedat']?.toString(),
    );
  }

  /// Erzeugt die normalisierten Teilnehmer-Datensätze (für das Tabellenblatt 'Teilnehmer' inkl. datumVon & datumBis).
  List<FahrgemeinschaftTeilnehmer> get teilnehmerEintraege {
    if (teilnehmerListe.isNotEmpty) {
      return teilnehmerListe;
    }
    return _synthesizeTeilnehmerListe(
      fgId: id,
      fgVon: datumVon,
      fgBis: datumBis,
      fahrerId: fahrerId,
      teilnehmerIds: teilnehmerIds,
      mitfahrerRouten: mitfahrerRouten,
      updatedAt: updatedAt,
    );
  }

  /// Erzeugt alle Option-B-Tabellenblatt-Zeilen (1 Zeile pro Etappe) für das Tabellenblatt 'Fahrstrecken'.
  List<Map<String, dynamic>> getFahrstreckenSheetRows({List<Person> allePersonen = const []}) {
    final rows = <Map<String, dynamic>>[];
    for (final fs in fahrstrecken) {
      rows.addAll(fs.toSheetRows(allePersonen: allePersonen));
    }
    return rows;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'createdByUserId': createdByUserId,
      'createdByUserEmail': createdByUserEmail,
      'datumVon': datumVon,
      'datumBis': datumBis,
      'fahrerId': fahrerId,
      'teilnehmer': teilnehmerEintraege.map((t) => t.toJson()).toList(),
      'teilnehmerIds': teilnehmerIds,
      'mitfahrerIds': mitfahrerIds,
      'fahrstrecken': fahrstrecken.map((f) => f.toJson()).toList(),
      'mitfahrerRouten': mitfahrerRouten.map((r) => r.toJson()).toList(),
      'gesamtEntfernungKm': gesamtEntfernungKm,
      'gesamtZeitdauerMinuten': gesamtZeitdauerMinuten,
      'monatsAbrechnungen': monatsAbrechnungen.map((a) => a.toJson()).toList(),
      'updatedAt': updatedAt,
    };
  }

  Fahrgemeinschaft copyWith({
    String? id,
    String? createdByUserId,
    String? createdByUserEmail,
    String? datumVon,
    String? datumBis,
    String? fahrerId,
    List<String>? teilnehmerIds,
    List<FahrgemeinschaftTeilnehmer>? teilnehmerListe,
    List<FahrstreckeZeitraum>? fahrstrecken,
    List<MitfahrerRouteInfo>? mitfahrerRouten,
    double? gesamtEntfernungKm,
    int? gesamtZeitdauerMinuten,
    List<MonatsAbrechnung>? monatsAbrechnungen,
    String? updatedAt,
  }) {
    final nextVon = datumVon ?? this.datumVon;
    final nextBis = datumBis ?? this.datumBis;
    final datesChanged = (datumVon != null && formatDateString(datumVon) != datumVonFormatted) ||
        (datumBis != null && formatDateString(datumBis) != datumBisFormatted);

    List<FahrgemeinschaftTeilnehmer> nextTeilnehmerListe;
    if (teilnehmerListe != null) {
      nextTeilnehmerListe = teilnehmerListe;
    } else if (teilnehmerIds != null || fahrerId != null) {
      // Legacy-Update über teilnehmerIds / fahrerId: neu ableiten, sofern keine speziellen Zeiträume gesetzt waren
      final allMatchFgRange = this.teilnehmerListe.every(
            (t) =>
                (t.datumVonFormatted.isEmpty || t.datumVonFormatted == datumVonFormatted) &&
                (t.datumBisFormatted.isEmpty || t.datumBisFormatted == datumBisFormatted),
          );
      nextTeilnehmerListe = allMatchFgRange ? const [] : this.teilnehmerListe;
    } else if (datesChanged) {
      // Wenn FG-Zeitraum verschoben wird, Teilnehmer mit bisherigem FG-Zeitraum mitführen
      nextTeilnehmerListe = this.teilnehmerListe.map((t) {
        final newTVon = (t.datumVonFormatted.isEmpty || t.datumVonFormatted == datumVonFormatted)
            ? formatDateString(nextVon)
            : t.datumVon;
        final newTBis = (t.datumBisFormatted.isEmpty || t.datumBisFormatted == datumBisFormatted)
            ? formatDateString(nextBis)
            : t.datumBis;
        return t.copyWith(datumVon: newTVon, datumBis: newTBis);
      }).toList();
    } else {
      nextTeilnehmerListe = this.teilnehmerListe;
    }

    return Fahrgemeinschaft(
      id: id ?? this.id,
      createdByUserId: createdByUserId ?? this.createdByUserId,
      createdByUserEmail: createdByUserEmail ?? this.createdByUserEmail,
      datumVon: nextVon,
      datumBis: nextBis,
      fahrerId: fahrerId ?? this.fahrerId,
      teilnehmerIds: teilnehmerIds ?? this.teilnehmerIds,
      teilnehmerListe: nextTeilnehmerListe,
      fahrstrecken: fahrstrecken ?? this.fahrstrecken,
      mitfahrerRouten: mitfahrerRouten ?? this.mitfahrerRouten,
      gesamtEntfernungKm: gesamtEntfernungKm ?? this.gesamtEntfernungKm,
      gesamtZeitdauerMinuten: gesamtZeitdauerMinuten ?? this.gesamtZeitdauerMinuten,
      monatsAbrechnungen: monatsAbrechnungen ?? this.monatsAbrechnungen,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
