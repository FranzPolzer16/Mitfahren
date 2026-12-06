import 'dart:convert';

/// Zeitlich abgegrenzte Wohnort- und Arbeitsplatzadresse einer Person
/// (entspricht einer Zeile im Tabellenblatt 'PersonAdressen').
class PersonAdresseZeitraum {
  final String id;
  final String personId;
  final String adresse; // Wohnort
  final String arbeitsplatzAdresse;
  final double entfernungWohnortArbeitsplatz;
  final String datumVon; // TT.MM.JJJJ (leer = ab Beginn)
  final String datumBis; // TT.MM.JJJJ (leer = unbefristet)
  final String? updatedAt;

  const PersonAdresseZeitraum({
    required this.id,
    required this.personId,
    required this.adresse,
    this.arbeitsplatzAdresse = '',
    this.entfernungWohnortArbeitsplatz = 0.0,
    this.datumVon = '',
    this.datumBis = '',
    this.updatedAt,
  });

  static DateTime? parseDate(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    final deRegex = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$');
    final deMatch = deRegex.firstMatch(clean);
    if (deMatch != null) {
      final d = int.tryParse(deMatch.group(1)!);
      final m = int.tryParse(deMatch.group(2)!);
      final y = int.tryParse(deMatch.group(3)!);
      if (d != null && m != null && y != null) {
        return DateTime(y, m, d);
      }
    }
    final iso = DateTime.tryParse(clean);
    if (iso != null) {
      final local = clean.contains('T') ? iso.toLocal() : iso;
      return DateTime(local.year, local.month, local.day);
    }
    return null;
  }

  static String formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';

  static String formatDateString(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '';
    final dt = parseDate(clean);
    return dt != null ? formatDate(dt) : clean;
  }

  String get datumVonFormatted => formatDateString(datumVon);
  String get datumBisFormatted => formatDateString(datumBis);

  String get zeitraumFormatted {
    final von = datumVonFormatted;
    final bis = datumBisFormatted;
    if (von.isEmpty && bis.isEmpty) return 'unbefristet';
    if (von.isNotEmpty && bis.isNotEmpty) return '$von – $bis';
    if (von.isNotEmpty) return 'ab $von';
    return 'bis $bis';
  }

  String get entfernungFormatted {
    if (entfernungWohnortArbeitsplatz <= 0) return 'Keine Angabe';
    if (entfernungWohnortArbeitsplatz == entfernungWohnortArbeitsplatz.roundToDouble()) {
      return '${entfernungWohnortArbeitsplatz.toInt()} km';
    }
    return '${entfernungWohnortArbeitsplatz.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  bool istGueltigAm(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    final von = parseDate(datumVon);
    final bis = parseDate(datumBis);
    if (von != null && d.isBefore(von)) return false;
    if (bis != null && d.isAfter(bis)) return false;
    return true;
  }

  factory PersonAdresseZeitraum.fromJson(Map<String, dynamic> json) {
    return PersonAdresseZeitraum(
      id: (json['id'] ?? '').toString().trim(),
      personId: (json['personId'] ?? json['personid'] ?? '').toString().trim(),
      adresse: (json['adresse'] ?? '').toString().trim(),
      arbeitsplatzAdresse: (json['arbeitsplatzAdresse'] ??
              json['arbeitsplatzadresse'] ??
              json['arbeitsplatz_adresse'] ??
              '')
          .toString()
          .trim(),
      entfernungWohnortArbeitsplatz: Person._parseDouble(
        json['entfernungWohnortArbeitsplatz'] ??
            json['entfernungwohnortarbeitsplatz'] ??
            json['entfernungArbeitsplatzKm'] ??
            0.0,
      ),
      datumVon: formatDateString((json['datumVon'] ?? json['datumvon'] ?? '').toString()),
      datumBis: formatDateString((json['datumBis'] ?? json['datumbis'] ?? '').toString()),
      updatedAt: (json['updatedAt'] ?? json['updatedat'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'personId': personId,
      'adresse': adresse,
      'arbeitsplatzAdresse': arbeitsplatzAdresse,
      'entfernungWohnortArbeitsplatz': entfernungWohnortArbeitsplatz,
      'datumVon': datumVonFormatted,
      'datumBis': datumBisFormatted,
      'updatedAt': updatedAt,
    };
  }

  PersonAdresseZeitraum copyWith({
    String? id,
    String? personId,
    String? adresse,
    String? arbeitsplatzAdresse,
    double? entfernungWohnortArbeitsplatz,
    String? datumVon,
    String? datumBis,
    String? updatedAt,
  }) {
    return PersonAdresseZeitraum(
      id: id ?? this.id,
      personId: personId ?? this.personId,
      adresse: adresse ?? this.adresse,
      arbeitsplatzAdresse: arbeitsplatzAdresse ?? this.arbeitsplatzAdresse,
      entfernungWohnortArbeitsplatz:
          entfernungWohnortArbeitsplatz ?? this.entfernungWohnortArbeitsplatz,
      datumVon: datumVon ?? this.datumVon,
      datumBis: datumBis ?? this.datumBis,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class Person {
  final String id;
  final String userId;
  final String userEmail;
  final String name; // Nachname
  final String vorname;
  final String geschlecht; // 'männlich', 'weiblich', 'divers' (direkt nach Vorname)
  final String email; // Kontakt-E-Mail
  final String telefonnummer;
  final String adresse;
  final String arbeitsplatzAdresse;
  final double entfernungWohnortArbeitsplatz; // Entfernung zwischen Wohnort und Arbeitsplatz (in km)
  final List<PersonAdresseZeitraum> adressen; // Zeitlich abgegrenzte Adress-Historie ('PersonAdressen')
  final String kfzMarke; // Mein Kfz: Marke
  final String kfzTyp; // Mein Kfz: Typ
  final String kfzZusatz; // Mein Kfz: Zusatz
  final String kfzBaujahr; // Mein Kfz: Baujahr
  final String kennzeichen; // Mein Kfz: Kennzeichen
  final int anzahlMitfahrer; // Anzahl der Personen, die ich mitnehmen kann
  final double kostenProKm; // Kosten pro KM (in €)
  final bool istFahrer; // Rolle: Fahrer
  final bool istMitfahrer; // Rolle: Mitfahrer
  final String? updatedAt;

  static const List<String> geschlechtOptionen = [
    'männlich',
    'weiblich',
    'divers',
  ];

  static const List<String> rollenOptionen = [
    'Fahrer',
    'Mitfahrer',
  ];

  Person({
    required this.id,
    required this.userId,
    required this.userEmail,
    required this.name,
    required this.vorname,
    this.geschlecht = '',
    required this.email,
    required this.telefonnummer,
    required this.adresse,
    this.arbeitsplatzAdresse = '',
    this.entfernungWohnortArbeitsplatz = 0.0,
    List<PersonAdresseZeitraum> adressen = const [],
    this.kfzMarke = '',
    this.kfzTyp = '',
    this.kfzZusatz = '',
    this.kfzBaujahr = '',
    this.kennzeichen = '',
    this.anzahlMitfahrer = 0,
    this.kostenProKm = 0.0,
    this.istFahrer = false,
    this.istMitfahrer = false,
    this.updatedAt,
  }) : adressen = _sortAdressen(adressen);

  static List<PersonAdresseZeitraum> _sortAdressen(List<PersonAdresseZeitraum> list) {
    if (list.isEmpty) return const [];
    final sorted = List<PersonAdresseZeitraum>.from(list);
    sorted.sort((a, b) {
      final da = PersonAdresseZeitraum.parseDate(a.datumVon);
      final db = PersonAdresseZeitraum.parseDate(b.datumVon);
      if (da == null && db == null) return 0;
      if (da == null) return -1;
      if (db == null) return 1;
      return da.compareTo(db);
    });
    return List.unmodifiable(sorted);
  }

  /// Gibt alle Adress-Zeiträume zurück; falls noch keine expliziten Einträge gepflegt sind,
  /// wird automatisch ein unbefristeter Standard-Eintrag aus den Stammdaten erzeugt.
  List<PersonAdresseZeitraum> get effektiveAdressen {
    if (adressen.isNotEmpty) return adressen;
    if (adresse.trim().isEmpty && arbeitsplatzAdresse.trim().isEmpty) {
      return const [];
    }
    return [
      PersonAdresseZeitraum(
        id: '${id}_adr_default',
        personId: id,
        adresse: adresse.trim(),
        arbeitsplatzAdresse: arbeitsplatzAdresse.trim(),
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        datumVon: '',
        datumBis: '',
        updatedAt: updatedAt,
      ),
    ];
  }

  /// Ermittelt die an einem bestimmten Stichtag gültige Wohnort-/Arbeitsplatzadresse dieser Person.
  PersonAdresseZeitraum getAdresseForDate(DateTime date) {
    final list = effektiveAdressen;
    if (list.isEmpty) {
      return PersonAdresseZeitraum(
        id: '${id}_adr_default',
        personId: id,
        adresse: adresse.trim(),
        arbeitsplatzAdresse: arbeitsplatzAdresse.trim(),
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        updatedAt: updatedAt,
      );
    }

    PersonAdresseZeitraum? match;
    for (final a in list) {
      if (a.istGueltigAm(date)) {
        match = a; // Bei Überschneidung gewinnt der später beginnende (aktuellere) Zeitraum
      }
    }
    if (match != null) return match;

    final d = DateTime(date.year, date.month, date.day);
    // Falls Datum vor dem frühesten Eintrag liegt -> frühesten Eintrag verwenden
    final firstStart = PersonAdresseZeitraum.parseDate(list.first.datumVon);
    if (firstStart != null && d.isBefore(firstStart)) {
      return list.first;
    }
    // Falls Datum nach dem letzten Eintrag liegt -> letzten Eintrag verwenden
    return list.last;
  }

  PersonAdresseZeitraum get aktuelleAdresse => getAdresseForDate(DateTime.now());

  String get fullName => '$vorname $name'.trim();

  /// Zusammengefasste Bezeichnung aus Marke, Typ, Zusatz und Baujahr
  String get fahrzeugtyp {
    final parts = <String>[
      if (kfzMarke.trim().isNotEmpty) kfzMarke.trim(),
      if (kfzTyp.trim().isNotEmpty) kfzTyp.trim(),
      if (kfzZusatz.trim().isNotEmpty) kfzZusatz.trim(),
      if (kfzBaujahr.trim().isNotEmpty) 'Bj. ${kfzBaujahr.trim()}',
    ];
    return parts.join(' ');
  }

  String get entfernungFormatted {
    if (entfernungWohnortArbeitsplatz == entfernungWohnortArbeitsplatz.roundToDouble()) {
      return '${entfernungWohnortArbeitsplatz.toInt()} km';
    }
    return '${entfernungWohnortArbeitsplatz.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  String get kostenProKmFormatted =>
      '${kostenProKm.toStringAsFixed(2).replaceAll('.', ',')} €';

  /// Liste der aktiven Rollen (Fahrer, Mitfahrer – beide können gleichzeitig aktiv sein)
  List<String> get rollen {
    final list = <String>[];
    if (istFahrer) list.add('Fahrer');
    if (istMitfahrer) list.add('Mitfahrer');
    return list;
  }

  String get rollenText => rollen.isEmpty ? 'Keine Rolle gewählt' : rollen.join(' & ');

  bool get hatKfzAngaben =>
      fahrzeugtyp.isNotEmpty ||
      kennzeichen.isNotEmpty ||
      anzahlMitfahrer > 0 ||
      kostenProKm > 0;

  static bool _parseBool(dynamic val) {
    if (val is bool) return val;
    if (val is num) return val != 0;
    if (val is String) {
      final lower = val.trim().toLowerCase();
      return lower == 'true' || lower == '1' || lower == 'ja' || lower == 'yes';
    }
    return false;
  }

  static int _parseInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    if (val is String) {
      return int.tryParse(val.trim()) ?? 0;
    }
    return 0;
  }

  static double _parseDouble(dynamic val) {
    if (val is double) return val;
    if (val is num) return val.toDouble();
    if (val is String) {
      final normalized = val.trim().replaceAll(',', '.');
      return double.tryParse(normalized) ?? 0.0;
    }
    return 0.0;
  }

  factory Person.fromJson(Map<String, dynamic> json) {
    final rollenRaw = json['rollen']?.toString().toLowerCase() ?? '';
    final parsedFahrer = json.containsKey('istFahrer') || json.containsKey('istfahrer')
        ? _parseBool(json['istFahrer'] ?? json['istfahrer'])
        : rollenRaw.contains('fahrer');
    final parsedMitfahrer = json.containsKey('istMitfahrer') || json.containsKey('istmitfahrer')
        ? _parseBool(json['istMitfahrer'] ?? json['istmitfahrer'])
        : rollenRaw.contains('mitfahrer');

    final marke = (json['kfzMarke'] ?? json['kfzmarke'] ?? json['marke'])?.toString().trim() ?? '';
    var typ = (json['kfzTyp'] ?? json['kfztyp'] ?? json['typ'])?.toString().trim() ?? '';
    final zusatz = (json['kfzZusatz'] ?? json['kfzzusatz'] ?? json['zusatz'])?.toString().trim() ?? '';
    final baujahr = (json['kfzBaujahr'] ?? json['kfzbaujahr'] ?? json['baujahr'])?.toString().trim() ?? '';
    final legacyFahrzeugtyp = (json['fahrzeugtyp'] ?? json['fahrzeugTyp'] ?? json['kfzFahrzeugtyp'])
            ?.toString()
            .trim() ??
        '';

    if (marke.isEmpty && typ.isEmpty && zusatz.isEmpty && legacyFahrzeugtyp.isNotEmpty) {
      typ = legacyFahrzeugtyp;
    }

    final rawAdressen = json['adressen'] ?? json['personAdressen'] ?? json['personadressen'];
    final parsedAdressen = <PersonAdresseZeitraum>[];
    if (rawAdressen is List) {
      for (final item in rawAdressen) {
        if (item is Map) {
          parsedAdressen.add(
            PersonAdresseZeitraum.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    } else if (rawAdressen is String && rawAdressen.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(rawAdressen.trim());
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              parsedAdressen.add(
                PersonAdresseZeitraum.fromJson(Map<String, dynamic>.from(item)),
              );
            }
          }
        }
      } catch (_) {}
    }

    return Person(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      userEmail: json['userEmail']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      vorname: json['vorname']?.toString() ?? '',
      geschlecht: (json['geschlecht'] ?? json['gender'])?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      telefonnummer: json['telefonnummer']?.toString() ?? '',
      adresse: json['adresse']?.toString() ?? '',
      arbeitsplatzAdresse: (json['arbeitsplatzAdresse'] ??
              json['arbeitsplatzadresse'] ??
              json['arbeitsplatz_adresse'])
          ?.toString() ??
          '',
      entfernungWohnortArbeitsplatz: _parseDouble(
        json['entfernungWohnortArbeitsplatz'] ??
            json['entfernungwohnortarbeitsplatz'] ??
            json['entfernungArbeitsplatzKm'] ??
            json['entfernung_wohnort_arbeitsplatz'],
      ),
      adressen: parsedAdressen,
      kfzMarke: marke,
      kfzTyp: typ,
      kfzZusatz: zusatz,
      kfzBaujahr: baujahr,
      kennzeichen: (json['kennzeichen'] ?? json['kfzKennzeichen'])?.toString() ?? '',
      anzahlMitfahrer: _parseInt(
        json['anzahlMitfahrer'] ??
            json['anzahlmitfahrer'] ??
            json['mitnahmeKapazitaet'] ??
            json['anzahlPersonen'],
      ),
      kostenProKm: _parseDouble(
        json['kostenProKm'] ?? json['kostenprokm'] ?? json['kosten_pro_km'],
      ),
      istFahrer: parsedFahrer,
      istMitfahrer: parsedMitfahrer,
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'userEmail': userEmail,
      'name': name,
      'vorname': vorname,
      'geschlecht': geschlecht,
      'email': email,
      'telefonnummer': telefonnummer,
      'adresse': adresse,
      'arbeitsplatzAdresse': arbeitsplatzAdresse,
      'entfernungWohnortArbeitsplatz': entfernungWohnortArbeitsplatz,
      'adressen': adressen.map((a) => a.toJson()).toList(),
      'kfzMarke': kfzMarke,
      'kfzTyp': kfzTyp,
      'kfzZusatz': kfzZusatz,
      'kfzBaujahr': kfzBaujahr,
      'fahrzeugtyp': fahrzeugtyp,
      'kennzeichen': kennzeichen,
      'anzahlMitfahrer': anzahlMitfahrer,
      'kostenProKm': kostenProKm,
      'istFahrer': istFahrer,
      'istMitfahrer': istMitfahrer,
      'updatedAt': updatedAt,
    };
  }

  Person copyWith({
    String? id,
    String? userId,
    String? userEmail,
    String? name,
    String? vorname,
    String? geschlecht,
    String? email,
    String? telefonnummer,
    String? adresse,
    String? arbeitsplatzAdresse,
    double? entfernungWohnortArbeitsplatz,
    List<PersonAdresseZeitraum>? adressen,
    String? kfzMarke,
    String? kfzTyp,
    String? kfzZusatz,
    String? kfzBaujahr,
    String? kennzeichen,
    int? anzahlMitfahrer,
    double? kostenProKm,
    bool? istFahrer,
    bool? istMitfahrer,
    String? updatedAt,
  }) {
    return Person(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userEmail: userEmail ?? this.userEmail,
      name: name ?? this.name,
      vorname: vorname ?? this.vorname,
      geschlecht: geschlecht ?? this.geschlecht,
      email: email ?? this.email,
      telefonnummer: telefonnummer ?? this.telefonnummer,
      adresse: adresse ?? this.adresse,
      arbeitsplatzAdresse: arbeitsplatzAdresse ?? this.arbeitsplatzAdresse,
      entfernungWohnortArbeitsplatz:
          entfernungWohnortArbeitsplatz ?? this.entfernungWohnortArbeitsplatz,
      adressen: adressen ?? this.adressen,
      kfzMarke: kfzMarke ?? this.kfzMarke,
      kfzTyp: kfzTyp ?? this.kfzTyp,
      kfzZusatz: kfzZusatz ?? this.kfzZusatz,
      kfzBaujahr: kfzBaujahr ?? this.kfzBaujahr,
      kennzeichen: kennzeichen ?? this.kennzeichen,
      anzahlMitfahrer: anzahlMitfahrer ?? this.anzahlMitfahrer,
      kostenProKm: kostenProKm ?? this.kostenProKm,
      istFahrer: istFahrer ?? this.istFahrer,
      istMitfahrer: istMitfahrer ?? this.istMitfahrer,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
