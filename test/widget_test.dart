import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mitfahren/models/fahrgemeinschaft.dart';
import 'package:mitfahren/models/person.dart';
import 'package:mitfahren/models/user.dart';
import 'package:mitfahren/providers/auth_provider.dart';
import 'package:mitfahren/providers/fahrgemeinschaft_provider.dart';
import 'package:mitfahren/providers/person_provider.dart';
import 'package:mitfahren/services/api_service.dart';
import 'package:mitfahren/services/storage_service.dart';
import 'package:mitfahren/views/fahrgemeinschaften/fahrgemeinschaft_dialog.dart';
import 'package:mitfahren/views/fahrgemeinschaften/fahrgemeinschaften_list_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Modell- & Logiktests', () {
    test('AppUser Erstellung und Serialisierung', () {
      final user = AppUser(
        id: 'u123',
        email: 'test@example.com',
        username: 'TestUser',
        token: 'token_abc',
      );

      final json = user.toJson();
      expect(json['id'], 'u123');
      expect(json['email'], 'test@example.com');
      expect(json['username'], 'TestUser');
      expect(json['token'], 'token_abc');

      final deserialized = AppUser.fromJson(json);
      expect(deserialized.id, 'u123');
      expect(deserialized.email, 'test@example.com');
      expect(deserialized.username, 'TestUser');
    });

    test(
        'Person Erstellung, Namensberechnung und Serialisierung inkl. Arbeitsplatzadresse, Geschlecht, Kfz (Marke, Typ, Zusatz, Baujahr) und Rollen',
        () {
      final person = Person(
        id: 'p123',
        userId: 'u123',
        userEmail: 'max@muster.de',
        name: 'Mustermann',
        vorname: 'Max',
        geschlecht: 'männlich',
        email: 'max@muster.de',
        telefonnummer: '+49 12345678',
        adresse: 'Musterweg 1',
        arbeitsplatzAdresse: 'Bürostraße 10',
        entfernungWohnortArbeitsplatz: 15.5,
        kfzMarke: 'VW',
        kfzTyp: 'Passat',
        kfzZusatz: 'Variant Kombi',
        kfzBaujahr: '2022',
        kennzeichen: 'B-MM 2026',
        anzahlMitfahrer: 3,
        kostenProKm: 0.30,
        istFahrer: true,
        istMitfahrer: true,
      );

      expect(person.fullName, 'Max Mustermann');
      expect(person.geschlecht, 'männlich');
      expect(Person.geschlechtOptionen,
          containsAll(['männlich', 'weiblich', 'divers']));
      expect(person.entfernungWohnortArbeitsplatz, 15.5);
      expect(person.entfernungFormatted, '15,5 km');
      expect(person.kfzMarke, 'VW');
      expect(person.kfzTyp, 'Passat');
      expect(person.kfzZusatz, 'Variant Kombi');
      expect(person.kfzBaujahr, '2022');
      expect(person.fahrzeugtyp, 'VW Passat Variant Kombi Bj. 2022');
      expect(person.kennzeichen, 'B-MM 2026');
      expect(person.anzahlMitfahrer, 3);
      expect(person.kostenProKm, 0.30);
      expect(person.istFahrer, isTrue);
      expect(person.istMitfahrer, isTrue);
      expect(person.rollen, ['Fahrer', 'Mitfahrer']);
      expect(person.rollenText, 'Fahrer & Mitfahrer');

      final json = person.toJson();
      expect(json['name'], 'Mustermann');
      expect(json['vorname'], 'Max');
      expect(json['geschlecht'], 'männlich');
      expect(json['userEmail'], 'max@muster.de');
      expect(json['adresse'], 'Musterweg 1');
      expect(json['arbeitsplatzAdresse'], 'Bürostraße 10');
      expect(json['entfernungWohnortArbeitsplatz'], 15.5);
      expect(json['kfzMarke'], 'VW');
      expect(json['kfzTyp'], 'Passat');
      expect(json['kfzZusatz'], 'Variant Kombi');
      expect(json['kfzBaujahr'], '2022');
      expect(json['fahrzeugtyp'], 'VW Passat Variant Kombi Bj. 2022');
      expect(json['kennzeichen'], 'B-MM 2026');
      expect(json['anzahlMitfahrer'], 3);
      expect(json['kostenProKm'], 0.30);
      expect(json['istFahrer'], isTrue);
      expect(json['istMitfahrer'], isTrue);

      final deserialized = Person.fromJson(json);
      expect(deserialized.fullName, 'Max Mustermann');
      expect(deserialized.geschlecht, 'männlich');
      expect(deserialized.telefonnummer, '+49 12345678');
      expect(deserialized.adresse, 'Musterweg 1');
      expect(deserialized.arbeitsplatzAdresse, 'Bürostraße 10');
      expect(deserialized.entfernungWohnortArbeitsplatz, 15.5);
      expect(deserialized.kfzMarke, 'VW');
      expect(deserialized.kfzTyp, 'Passat');
      expect(deserialized.kfzZusatz, 'Variant Kombi');
      expect(deserialized.kfzBaujahr, '2022');
      expect(deserialized.fahrzeugtyp, 'VW Passat Variant Kombi Bj. 2022');
      expect(deserialized.kennzeichen, 'B-MM 2026');
      expect(deserialized.anzahlMitfahrer, 3);
      expect(deserialized.kostenProKm, 0.30);
      expect(deserialized.istFahrer, isTrue);
      expect(deserialized.istMitfahrer, isTrue);

      final updatedDivers = deserialized.copyWith(
        arbeitsplatzAdresse: 'Neuer Gewerbepark 5',
        geschlecht: 'divers',
        istFahrer: false,
        istMitfahrer: true,
      );
      expect(updatedDivers.arbeitsplatzAdresse, 'Neuer Gewerbepark 5');
      expect(updatedDivers.geschlecht, 'divers');
      expect(updatedDivers.istFahrer, isFalse);
      expect(updatedDivers.istMitfahrer, isTrue);
      expect(updatedDivers.rollen, ['Mitfahrer']);
      expect(updatedDivers.fullName, 'Max Mustermann');

      final updatedWeiblich = updatedDivers.copyWith(geschlecht: 'weiblich');
      expect(updatedWeiblich.geschlecht, 'weiblich');
    });

    test('Sicherheitsüberprüfung: Nur Eigentümer darf Datensatz ändern', () {
      final ownerUser = AppUser(
        id: 'u_owner',
        email: 'owner@beispiel.de',
        username: 'OwnerUser',
      );

      final otherUser = AppUser(
        id: 'u_other',
        email: 'other@beispiel.de',
        username: 'OtherUser',
      );

      final personRecord = Person(
        id: 'p_1',
        userId: 'u_owner',
        userEmail: 'owner@beispiel.de',
        name: 'Schmidt',
        vorname: 'Johann',
        email: 'johann.schmidt@beispiel.de',
        telefonnummer: '012345',
        adresse: 'Hauptstr. 10',
      );

      // Prüfe Eigentümerschaft
      final isOwnerAllowed = personRecord.userEmail.toLowerCase() ==
              ownerUser.email.toLowerCase() ||
          personRecord.userId == ownerUser.id;
      final isOtherAllowed = personRecord.userEmail.toLowerCase() ==
              otherUser.email.toLowerCase() ||
          personRecord.userId == otherUser.id;

      expect(isOwnerAllowed, isTrue);
      expect(isOtherAllowed, isFalse);
    });

    test(
        'Fahrgemeinschaft: Datum von/bis, 1 Fahrer, beliebig viele Mitfahrer, Kfz- und Teilnehmerdaten',
        () {
      final fahrer = Person(
        id: 'p_fahrer',
        userId: 'u_1',
        userEmail: 'max@muster.de',
        name: 'Mustermann',
        vorname: 'Max',
        email: 'max@muster.de',
        telefonnummer: '+49 170 1111111',
        adresse: 'Musterstr. 1, 10115 Berlin',
        entfernungWohnortArbeitsplatz: 12.5,
        kfzMarke: 'VW',
        kfzTyp: 'Passat',
        kfzZusatz: 'Variant 2.0 TDI',
        kennzeichen: 'B-MM 2026',
        kostenProKm: 0.30,
        istFahrer: true,
      );

      final mitfahrer1 = Person(
        id: 'p_m1',
        userId: 'u_2',
        userEmail: 'anna@schmidt.de',
        name: 'Schmidt',
        vorname: 'Anna',
        email: 'anna@schmidt.de',
        telefonnummer: '+49 171 2222222',
        adresse: 'Goethestr. 5, 10117 Berlin',
        entfernungWohnortArbeitsplatz: 18.0,
        istMitfahrer: true,
      );

      final mitfahrer2 = Person(
        id: 'p_m2',
        userId: 'u_3',
        userEmail: 'lisa@becker.de',
        name: 'Becker',
        vorname: 'Lisa',
        email: 'lisa@becker.de',
        telefonnummer: '+49 152 3333333',
        adresse: 'Hauptstr. 88, 10119 Berlin',
        entfernungWohnortArbeitsplatz: 8.5,
        istMitfahrer: true,
      );

      final allePersonen = [fahrer, mitfahrer1, mitfahrer2];

      final fg = Fahrgemeinschaft(
        id: 'fg_1',
        datumVon: '01.11.2026',
        datumBis: '30.11.2026',
        fahrerId: 'p_fahrer',
        teilnehmerIds: ['p_fahrer', 'p_m1', 'p_m2'],
      );

      expect(fg.datumVonFormatted, '01.11.2026');
      expect(fg.datumBisFormatted, '30.11.2026');
      expect(fg.fahrerId, 'p_fahrer');
      expect(fg.mitfahrerIds, ['p_m1', 'p_m2']);
      expect(fg.anzahlTeilnehmer, 3);
      expect(fg.anzahlMitfahrer, 2);

      final resolvedFahrer = fg.getFahrer(allePersonen)!;
      expect(resolvedFahrer.kfzMarke, 'VW');
      expect(resolvedFahrer.kfzTyp, 'Passat');
      expect(resolvedFahrer.kfzZusatz, 'Variant 2.0 TDI');
      expect(resolvedFahrer.kennzeichen, 'B-MM 2026');
      expect(resolvedFahrer.kostenProKm, 0.30);

      final resolvedTeilnehmer = fg.getTeilnehmer(allePersonen);
      expect(resolvedTeilnehmer.length, 3);
      expect(resolvedTeilnehmer.first.id, 'p_fahrer');
      expect(resolvedTeilnehmer[1].adresse, 'Goethestr. 5, 10117 Berlin');
      expect(resolvedTeilnehmer[1].entfernungFormatted, '18 km');
      expect(resolvedTeilnehmer[1].telefonnummer, '+49 171 2222222');
      expect(resolvedTeilnehmer[1].email, 'anna@schmidt.de');

      final json = fg.toJson();
      final deserialized = Fahrgemeinschaft.fromJson(json);
      expect(deserialized.datumVon, '01.11.2026');
      expect(deserialized.datumBis, '30.11.2026');
      expect(deserialized.fahrerId, 'p_fahrer');
      expect(deserialized.mitfahrerIds, ['p_m1', 'p_m2']);
    });

    test(
        'Entfernungsberechnung bei fehlendem Wert sowie bei Änderung von Wohnort- oder Arbeitsplatzadresse',
        () async {
      SharedPreferences.setMockInitialValues({'is_demo_mode': true});
      final storage = await StorageService.init();
      final api = ApiService(storage);

      final user = AppUser(
        id: 'user_dist_test',
        email: 'dist@test.de',
        username: 'DistUser',
        token: 'demo_token',
      );

      // 1. Anlegen ohne Entfernungsangabe -> wird automatisch berechnet
      final created = await api.createPerson(
        token: user.token,
        currentUser: user,
        name: 'Tester',
        vorname: 'Tim',
        email: 'dist@test.de',
        telefonnummer: '01701234',
        adresse: 'Alexanderplatz 1, 10178 Berlin',
        arbeitsplatzAdresse: 'Kurfürstendamm 20, 10719 Berlin',
        entfernungWohnortArbeitsplatz: 0.0,
      );
      expect(created.entfernungWohnortArbeitsplatz, greaterThan(0.0));
      final initialDistance = created.entfernungWohnortArbeitsplatz;

      // 2. Änderung der Arbeitsplatzadresse -> Entfernung wird automatisch neu berechnet
      final updatedArbeitsplatz = await api.updatePerson(
        token: user.token,
        currentUser: user,
        id: created.id,
        name: 'Tester',
        vorname: 'Tim',
        email: 'dist@test.de',
        telefonnummer: '01701234',
        adresse: 'Alexanderplatz 1, 10178 Berlin',
        arbeitsplatzAdresse: 'Spandauer Damm 10, 14059 Berlin',
        entfernungWohnortArbeitsplatz: initialDistance,
      );
      expect(
          updatedArbeitsplatz.entfernungWohnortArbeitsplatz, greaterThan(0.0));
      expect(updatedArbeitsplatz.entfernungWohnortArbeitsplatz,
          isNot(equals(initialDistance)));

      // 3. Änderung der Wohnortadresse -> Entfernung wird automatisch neu berechnet
      final secondDistance = updatedArbeitsplatz.entfernungWohnortArbeitsplatz;
      final updatedWohnort = await api.updatePerson(
        token: user.token,
        currentUser: user,
        id: created.id,
        name: 'Tester',
        vorname: 'Tim',
        email: 'dist@test.de',
        telefonnummer: '01701234',
        adresse: 'Schlossstraße 5, 12163 Berlin',
        arbeitsplatzAdresse: 'Spandauer Damm 10, 14059 Berlin',
        entfernungWohnortArbeitsplatz: secondDistance,
      );
      expect(updatedWohnort.entfernungWohnortArbeitsplatz, greaterThan(0.0));
      expect(updatedWohnort.entfernungWohnortArbeitsplatz,
          isNot(equals(secondDistance)));
    });

    test(
        'Optimale Mitfahrer-Reihenfolge, Kilometer und Zeitdauer pro Mitfahrer in Fahrgemeinschaft',
        () async {
      SharedPreferences.setMockInitialValues({'is_demo_mode': true});
      final storage = await StorageService.init();
      final api = ApiService(storage);

      final fahrer = Person(
        id: 'p_f',
        userId: 'u_f',
        userEmail: 'fahrer@test.de',
        name: 'Fahrer',
        vorname: 'Frank',
        email: 'fahrer@test.de',
        telefonnummer: '0170111',
        adresse: 'Musterstraße 12, 10115 Berlin',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        istFahrer: true,
      );

      final mitfahrerA = Person(
        id: 'p_ma',
        userId: 'u_ma',
        userEmail: 'anna@test.de',
        name: 'Schmidt',
        vorname: 'Anna',
        email: 'anna@test.de',
        telefonnummer: '0170222',
        adresse: 'Goethestraße 5, 80336 München',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        istMitfahrer: true,
      );

      final mitfahrerB = Person(
        id: 'p_mb',
        userId: 'u_mb',
        userEmail: 'lisa@test.de',
        name: 'Becker',
        vorname: 'Lisa',
        email: 'lisa@test.de',
        telefonnummer: '0170333',
        adresse: 'Hauptstraße 88, 50667 Köln',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        istMitfahrer: true,
      );

      final allePersonen = [fahrer, mitfahrerA, mitfahrerB];

      final fg = Fahrgemeinschaft(
        id: 'fg_route_test',
        datumVon: '01.11.2026',
        datumBis: '30.11.2026',
        fahrerId: 'p_f',
        teilnehmerIds: ['p_f', 'p_ma', 'p_mb'],
      );

      final optimized = await api.calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: fg,
        allePersonen: allePersonen,
        persist: true,
      );

      expect(optimized.mitfahrerRouten.length, 2);
      expect(optimized.hatVollstaendigeRoutenInfos, isTrue);

      final firstRoute = optimized.mitfahrerRouten[0];
      final secondRoute = optimized.mitfahrerRouten[1];

      expect(firstRoute.reihenfolge, 1);
      expect(firstRoute.vonIstFahrer, isTrue);
      expect(firstRoute.vonPersonId, 'p_f');
      expect(firstRoute.vonAdresse, 'Musterstraße 12, 10115 Berlin');
      expect(firstRoute.entfernungKm, greaterThan(0.0));
      expect(firstRoute.zeitdauerMinuten, greaterThan(0));

      expect(secondRoute.reihenfolge, 2);
      expect(secondRoute.vonIstFahrer, isFalse);
      expect(secondRoute.vonPersonId, firstRoute.mitfahrerId);
      expect(secondRoute.vonAdresse, firstRoute.nachAdresse);
      expect(secondRoute.entfernungKm, greaterThan(0.0));
      expect(secondRoute.zeitdauerMinuten, greaterThan(0));

      // Reihenfolge der Mitfahrer wird bei getMitfahrer / getTeilnehmer berücksichtigt
      final orderedMitfahrer = optimized.getMitfahrer(allePersonen);
      expect(orderedMitfahrer.map((m) => m.id).toList(), [
        firstRoute.mitfahrerId,
        secondRoute.mitfahrerId,
      ]);

      // Serialisierung & Deserialisierung erhält Reihenfolge und Routen-Infos
      final restored = Fahrgemeinschaft.fromJson(optimized.toJson());
      expect(restored.mitfahrerIds,
          [firstRoute.mitfahrerId, secondRoute.mitfahrerId]);
      expect(restored.mitfahrerRouten.length, 2);
      expect(restored.mitfahrerRouten[0].entfernungKm, firstRoute.entfernungKm);
      expect(restored.mitfahrerRouten[1].zeitdauerMinuten,
          secondRoute.zeitdauerMinuten);
    });

    test(
        'Monatsabrechnung (MM/JJJJ): Mo-Fr ohne Feiertage, Beginn/Ende, Fahrer-Vergütung und Aufteilung auf Mitfahrer (inkl. Hin- & Rückfahrt)',
        () async {
      SharedPreferences.setMockInitialValues({'is_demo_mode': true});
      final storage = await StorageService.init();
      final api = ApiService(storage);

      final fahrer = Person(
        id: 'p_fahrer',
        userId: 'u_f',
        userEmail: 'fahrer@test.de',
        name: 'Mustermann',
        vorname: 'Max',
        email: 'fahrer@test.de',
        telefonnummer: '01701',
        adresse: 'Fahrerweg 1, 10115 Berlin',
        arbeitsplatzAdresse: 'Zielplatz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 25.0,
        kostenProKm: 0.30,
        istFahrer: true,
      );

      final mitfahrer1 = Person(
        id: 'p_m1',
        userId: 'u_m1',
        userEmail: 'm1@test.de',
        name: 'Schmidt',
        vorname: 'Anna',
        email: 'm1@test.de',
        telefonnummer: '01702',
        adresse: 'Stopp 1, 10117 Berlin',
        arbeitsplatzAdresse: 'Zielplatz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 18.0,
        istMitfahrer: true,
      );

      final mitfahrer2 = Person(
        id: 'p_m2',
        userId: 'u_m2',
        userEmail: 'm2@test.de',
        name: 'Becker',
        vorname: 'Lisa',
        email: 'm2@test.de',
        telefonnummer: '01703',
        adresse: 'Stopp 2, 10119 Berlin',
        arbeitsplatzAdresse: 'Zielplatz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz:
            8.0, // Letzte Strecke zum Arbeitsplatz = 8 km
        istMitfahrer: true,
      );

      final allePersonen = [fahrer, mitfahrer1, mitfahrer2];

      final fg = Fahrgemeinschaft(
        id: 'fg_abr_1',
        datumVon: '01.11.2026',
        datumBis: '30.11.2026',
        fahrerId: 'p_fahrer',
        teilnehmerIds: ['p_fahrer', 'p_m1', 'p_m2'],
        mitfahrerRouten: const [
          MitfahrerRouteInfo(
            mitfahrerId: 'p_m1',
            reihenfolge: 1,
            vonPersonId: 'p_fahrer',
            vonIstFahrer: true,
            entfernungKm:
                5.0, // Anfahrt Fahrer -> 1. Mitfahrer (wird nicht vergütet)
            zeitdauerMinuten: 8,
          ),
          MitfahrerRouteInfo(
            mitfahrerId: 'p_m2',
            reihenfolge: 2,
            vonPersonId: 'p_m1',
            vonIstFahrer: false,
            entfernungKm:
                10.0, // Strecke 1: 1. Mitfahrer -> 2. Mitfahrer = 10 km
            zeitdauerMinuten: 14,
          ),
        ],
      );

      // November 2026: 21 Werktage (Mo-Fr), 0 bundesweite Feiertage an Werktagen
      // Strecke 1 (M1 -> M2, 10 km, 1 Mitfahrender [M1]):
      //   Fahrer/Tag (Hin+Rück): 0,30 * 10 * 2 = 6,00 €
      //   M1/Tag (Hin+Rück): (0,30 * 10 / 1) * 2 = 6,00 €
      // Strecke 2 (M2 -> Arbeitsplatz, 8 km, 2 Mitfahrende [M1, M2]):
      //   Fahrer/Tag (Hin+Rück): 0,30 * 8 * 2 = 4,80 €
      //   M1/Tag (Hin+Rück): (0,30 * 8 / 2) * 2 = 2,40 €
      //   M2/Tag (Hin+Rück): (0,30 * 8 / 2) * 2 = 2,40 €
      // Gesamt pro Tag: Fahrer = 10,80 € (M1 = 8,40 €, M2 = 2,40 €)
      // Gesamt Monat (21 Fahrttage): Fahrer = 226,80 € (M1 = 176,40 €, M2 = 50,40 €)
      final abrNov = fg.calculateMonatsAbrechnung(
        monat: '11/2026',
        allePersonen: allePersonen,
      );

      expect(abrNov.monat, '11/2026');
      expect(abrNov.anzahlFahrttage, 21);
      expect(abrNov.verguetungFahrerProTag, closeTo(10.80, 0.001));
      expect(abrNov.gesamtKosten, closeTo(226.80, 0.001));
      expect(abrNov.mitfahrerAufteilung.length, 2);
      expect(abrNov.mitfahrerAufteilung[0].mitfahrerId, 'p_m1');
      expect(abrNov.mitfahrerAufteilung[0].kostenProTagHinUndRueck,
          closeTo(8.40, 0.001));
      expect(abrNov.mitfahrerAufteilung[0].gesamtKostenMonat,
          closeTo(176.40, 0.001));
      expect(abrNov.mitfahrerAufteilung[1].mitfahrerId, 'p_m2');
      expect(abrNov.mitfahrerAufteilung[1].kostenProTagHinUndRueck,
          closeTo(2.40, 0.001));
      expect(abrNov.mitfahrerAufteilung[1].gesamtKostenMonat,
          closeTo(50.40, 0.001));

      // Feiertage & Zeitraum-Berücksichtigung testen (Mai 2026 hat 3 Feiertage auf Mo-Fr: 01.05., 14.05., 25.05.)
      final fgMai = fg.copyWith(datumVon: '01.05.2026', datumBis: '31.05.2026');
      final abrMai = fgMai.calculateMonatsAbrechnung(
        monat: '05/2026',
        allePersonen: allePersonen,
      );
      expect(abrMai.anzahlFeiertageWerktags, 3);
      expect(abrMai.anzahlFahrttage,
          18); // 21 Mo-Fr Tage minus 3 Feiertage = 18 Fahrttage
      expect(abrMai.gesamtKosten, closeTo(18 * 10.80, 0.001));

      // ApiService: Abrechnung für alle Fahrgemeinschaften anstoßen und ablegen
      final allCalculated =
          await api.calculateAbrechnungForAllFahrgemeinschaften(
        fahrgemeinschaften: [fg],
        allePersonen: allePersonen,
        monat: '11/2026',
        persist: true,
      );
      expect(allCalculated.first.getAbrechnungForMonat('11/2026'), isNotNull);
      expect(allCalculated.first.getAbrechnungForMonat('11/2026')!.gesamtKosten,
          closeTo(226.80, 0.001));

      // Prüfe normalisierte Teilnehmer-Datensätze (für das eigene Tabellenblatt 'Teilnehmer')
      final teilnehmerRows = allCalculated.first.teilnehmerEintraege;
      expect(teilnehmerRows.length, 3);
      expect(teilnehmerRows[0].rolle, 'Fahrer');
      expect(teilnehmerRows[0].reihenfolge, 0);
      expect(teilnehmerRows[0].personId, 'p_fahrer');
      expect(teilnehmerRows[1].rolle, 'Mitfahrer');
      expect(teilnehmerRows[1].reihenfolge, 1);
      expect(teilnehmerRows[1].personId, 'p_m1');
      expect(teilnehmerRows[2].rolle, 'Mitfahrer');
      expect(teilnehmerRows[2].reihenfolge, 2);
      expect(teilnehmerRows[2].personId, 'p_m2');

      // Deserialisierung rein aus normalisierten 'teilnehmer'- und 'monatsAbrechnungen'-Tabellenblatt-Zeilen
      final fromNormalizedSheets = Fahrgemeinschaft.fromJson({
        'id': 'fg_abr_1',
        'datumVon': '01.11.2026',
        'datumBis': '30.11.2026',
        'fahrerId': 'p_fahrer',
        'teilnehmer': teilnehmerRows.map((t) => t.toJson()).toList(),
        'monatsAbrechnungen': allCalculated.first.monatsAbrechnungen
            .map((a) => a.toJson())
            .toList(),
      });
      expect(fromNormalizedSheets.fahrerId, 'p_fahrer');
      expect(fromNormalizedSheets.mitfahrerIds, ['p_m1', 'p_m2']);
      expect(fromNormalizedSheets.mitfahrerRouten.length, 2);
      expect(
          fromNormalizedSheets.getAbrechnungForMonat('11/2026')!.gesamtKosten,
          closeTo(226.80, 0.001));
    });

    test(
        'MonatsAbrechnung zeigt bei vollständigem Datum (z. B. aus Google Sheets) immer MM/JJJJ',
        () {
      // Fall 1: Google Sheets JS-Date-String mit monatZahl & jahr
      final fromJsDate = MonatsAbrechnung.fromJson({
        'monat':
            'Sun Nov 01 2026 00:00:00 GMT+0100 (Central European Standard Time)',
        'monatZahl': 11,
        'jahr': 2026,
        'zeitraumVon':
            'Sun Nov 01 2026 00:00:00 GMT+0100 (Central European Standard Time)',
        'zeitraumBis':
            'Mon Nov 30 2026 00:00:00 GMT+0100 (Central European Standard Time)',
        'anzahlFahrttage': 21,
        'fahrerId': 'p_f',
        'fahrerName': 'Max Mustermann',
        'kostenProKm': 0.30,
        'verguetungsStreckeKmEinfach': 10.0,
        'verguetungsStreckeKmHinUndRueckTag': 20.0,
        'verguetungFahrerProTag': 6.0,
        'gesamtKosten': 126.0,
        'mitfahrerAufteilung': [],
      });
      expect(fromJsDate.monat, '11/2026');
      expect(fromJsDate.monatFormatted, '11/2026');
      expect(fromJsDate.zeitraumVon, '01.11.2026');
      expect(fromJsDate.zeitraumBis, '30.11.2026');

      // Fall 2: JS-Date-String ohne monatZahl/jahr
      final fromJsDateOnly = MonatsAbrechnung.fromJson({
        'monat':
            'Sat Aug 01 2026 00:00:00 GMT+0200 (Central European Summer Time)',
        'anzahlFahrttage': 21,
        'fahrerId': 'p_f',
        'fahrerName': 'Max Mustermann',
        'kostenProKm': 0.30,
        'verguetungsStreckeKmEinfach': 10.0,
        'verguetungsStreckeKmHinUndRueckTag': 20.0,
        'verguetungFahrerProTag': 6.0,
        'gesamtKosten': 126.0,
        'mitfahrerAufteilung': [],
      });
      expect(fromJsDateOnly.monat, '08/2026');
      expect(fromJsDateOnly.monatFormatted, '08/2026');
      expect(fromJsDateOnly.monatZahl, 8);
      expect(fromJsDateOnly.jahr, 2026);

      // Fall 3: Deutsches Komplettdatum TT.MM.JJJJ
      final fromGermanDate = MonatsAbrechnung.fromJson({
        'monat': '01.05.2026',
        'anzahlFahrttage': 18,
        'fahrerId': 'p_f',
        'fahrerName': 'Max Mustermann',
        'kostenProKm': 0.30,
        'verguetungsStreckeKmEinfach': 10.0,
        'verguetungsStreckeKmHinUndRueckTag': 20.0,
        'verguetungFahrerProTag': 6.0,
        'gesamtKosten': 108.0,
        'mitfahrerAufteilung': [],
      });
      expect(fromGermanDate.monat, '05/2026');
      expect(fromGermanDate.monatFormatted, '05/2026');

      // Fall 4: UTC-verschobener ISO-String, aber korrekte monatZahl/jahr aus Tabelle
      final fromUtcIso = MonatsAbrechnung.fromJson({
        'monat': '2026-10-31T23:00:00.000Z',
        'monatZahl': 11,
        'jahr': 2026,
        'anzahlFahrttage': 21,
        'fahrerId': 'p_f',
        'fahrerName': 'Max Mustermann',
        'kostenProKm': 0.30,
        'verguetungsStreckeKmEinfach': 10.0,
        'verguetungsStreckeKmHinUndRueckTag': 20.0,
        'verguetungFahrerProTag': 6.0,
        'gesamtKosten': 126.0,
        'mitfahrerAufteilung': [],
      });
      expect(fromUtcIso.monat, '11/2026');
      expect(fromUtcIso.monatFormatted, '11/2026');

      // Fall 5: Direkt konstruierte Instanz mit komplettem Datum im monat-Feld
      const directWithFullDate = MonatsAbrechnung(
        monat: '01.11.2026',
        monatZahl: 11,
        jahr: 2026,
        zeitraumVon: '01.11.2026',
        zeitraumBis: '30.11.2026',
        anzahlFahrttage: 21,
        fahrerId: 'p_f',
        fahrerName: 'Max Mustermann',
        kostenProKm: 0.30,
        verguetungsStreckeKmEinfach: 10.0,
        verguetungsStreckeKmHinUndRueckTag: 20.0,
        verguetungFahrerProTag: 6.0,
        gesamtKosten: 126.0,
        mitfahrerAufteilung: [],
      );
      expect(directWithFullDate.monatFormatted, '11/2026');
      expect(directWithFullDate.toJson()['monat'], '11/2026');
    });

    testWidgets(
        'UI-Übersicht der Monatsabrechnung zeigt nur MM/JJJJ statt komplettem Datum',
        (tester) async {
      late AuthProvider authProvider;
      late PersonProvider personProvider;
      late FahrgemeinschaftProvider fgProvider;

      final lastCompleted = Fahrgemeinschaft.lastCompletedMonatJahrTuple();
      final prevMonthDt =
          DateTime(lastCompleted.jahr, lastCompleted.monat - 1, 1);
      final lastCompletedStr = Fahrgemeinschaft.formatMonatJahr(
        lastCompleted.monat,
        lastCompleted.jahr,
      );
      final prevMonthStr = Fahrgemeinschaft.formatMonatJahr(
        prevMonthDt.month,
        prevMonthDt.year,
      );
      final prevMonthDeFullDate =
          '01.${prevMonthDt.month.toString().padLeft(2, '0')}.${prevMonthDt.year}';
      final lastCompletedEnd =
          DateTime(lastCompleted.jahr, lastCompleted.monat + 1, 0);
      final lastCompletedEndDe =
          '${lastCompletedEnd.day.toString().padLeft(2, '0')}.${lastCompletedEnd.month.toString().padLeft(2, '0')}.${lastCompletedEnd.year}';

      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({'is_demo_mode': true});
        final storage = await StorageService.init();
        final api = ApiService(storage);

        final fgWithFullDateMonat = Fahrgemeinschaft(
          id: 'fg_ui_test',
          datumVon: prevMonthDeFullDate,
          datumBis: lastCompletedEndDe,
          fahrerId: 'person_demo_1',
          teilnehmerIds: ['person_demo_1', 'person_demo_2'],
          mitfahrerRouten: const [
            MitfahrerRouteInfo(
              mitfahrerId: 'person_demo_2',
              reihenfolge: 1,
              vonPersonId: 'person_demo_1',
              vonIstFahrer: true,
              entfernungKm: 10.0,
              zeitdauerMinuten: 15,
            ),
          ],
          monatsAbrechnungen: [
            MonatsAbrechnung(
              monat:
                  'Thu Oct 01 ${lastCompleted.jahr} 00:00:00 GMT+0200 (Central European Summer Time)',
              monatZahl: lastCompleted.monat,
              jahr: lastCompleted.jahr,
              zeitraumVon:
                  '01.${lastCompleted.monat.toString().padLeft(2, '0')}.${lastCompleted.jahr}',
              zeitraumBis: lastCompletedEndDe,
              anzahlFahrttage: 21,
              fahrerId: 'person_demo_1',
              fahrerName: 'Max Mustermann',
              kostenProKm: 0.30,
              verguetungsStreckeKmEinfach: 10.0,
              verguetungsStreckeKmHinUndRueckTag: 20.0,
              verguetungFahrerProTag: 6.0,
              gesamtKosten: 126.0,
              mitfahrerAufteilung: const [
                MitfahrerAbrechnungInfo(
                  mitfahrerId: 'person_demo_2',
                  mitfahrerName: 'Anna Schmidt',
                  reihenfolge: 1,
                  anzahlFahrttage: 21,
                  kostenProTagEinfach: 3.0,
                  kostenProTagHinUndRueck: 6.0,
                  gesamtKostenMonat: 126.0,
                ),
              ],
            ),
            MonatsAbrechnung(
              monat: prevMonthDeFullDate,
              monatZahl: prevMonthDt.month,
              jahr: prevMonthDt.year,
              zeitraumVon: prevMonthDeFullDate,
              zeitraumBis: prevMonthDeFullDate,
              anzahlFahrttage: 22,
              fahrerId: 'person_demo_1',
              fahrerName: 'Max Mustermann',
              kostenProKm: 0.30,
              verguetungsStreckeKmEinfach: 10.0,
              verguetungsStreckeKmHinUndRueckTag: 20.0,
              verguetungFahrerProTag: 6.0,
              gesamtKosten: 132.0,
              mitfahrerAufteilung: const [],
            ),
          ],
        );
        await storage.saveLocalFahrgemeinschaften([fgWithFullDateMonat]);

        authProvider = AuthProvider(api, storage);
        personProvider = PersonProvider(api);
        fgProvider = FahrgemeinschaftProvider(api);

        final demoUser = AppUser(
          id: 'user_demo_1',
          email: 'max@muster.de',
          username: 'MaxMuster',
          token: 'demo_token',
        );
        await personProvider.fetchPersons(demoUser);
        await fgProvider.fetchFahrgemeinschaften(
          demoUser,
          allePersonen: personProvider.persons,
        );
      });

      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: personProvider),
            ChangeNotifierProvider.value(value: fgProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: FahrgemeinschaftenListView(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Monatsabrechnung ($lastCompletedStr)'), findsOneWidget);
      expect(find.text('Aufteilung auf die Mitfahrenden ($lastCompletedStr):'),
          findsOneWidget);
      expect(find.textContaining('$lastCompletedStr: '), findsOneWidget);
      expect(find.textContaining('$prevMonthStr: '), findsOneWidget);
      expect(find.textContaining('Thu Oct 01'), findsNothing);
      expect(find.textContaining('$prevMonthDeFullDate:'), findsNothing);
    });

    test(
        'Automatische Abrechnungen nur für abgeschlossene Vergangenheit, Bereinigung zukünftiger und manuelle Zukunfts-Abrechnung im Zeitraum',
        () async {
      SharedPreferences.setMockInitialValues({'is_demo_mode': true});
      final storage = await StorageService.init();
      final api = ApiService(storage);

      // Referenzdatum: 19.11.2026 -> letzter abgeschlossener Monat = 10/2026
      // 11/2026 ist teilweise in der Zukunft, 12/2026 & 01/2027 sind vollständig in der Zukunft
      final refDate = DateTime(2026, 11, 19);

      expect(Fahrgemeinschaft.lastCompletedMonatJahr(now: refDate), '10/2026');
      expect(
          Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(10, 2026,
              now: refDate),
          isTrue);
      expect(
          Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(11, 2026,
              now: refDate),
          isFalse);
      expect(
          Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(12, 2026,
              now: refDate),
          isFalse);

      final fahrer = Person(
        id: 'p_f',
        userId: 'u_f',
        userEmail: 'fahrer@test.de',
        name: 'Mustermann',
        vorname: 'Max',
        email: 'fahrer@test.de',
        telefonnummer: '01701',
        adresse: 'Musterstraße 12, 10115 Berlin',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 12.5,
        kostenProKm: 0.30,
        istFahrer: true,
      );
      final mitfahrer = Person(
        id: 'p_m1',
        userId: 'u_m1',
        userEmail: 'anna@test.de',
        name: 'Schmidt',
        vorname: 'Anna',
        email: 'anna@test.de',
        telefonnummer: '01702',
        adresse: 'Goethestraße 5, 80336 München',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 10.0,
        istMitfahrer: true,
      );
      final allePersonen = [fahrer, mitfahrer];

      // FG gültig von 01.09.2026 bis 31.12.2026
      final fg = Fahrgemeinschaft(
        id: 'fg_rules_1',
        datumVon: '01.09.2026',
        datumBis: '31.12.2026',
        fahrerId: 'p_f',
        teilnehmerIds: ['p_f', 'p_m1'],
        mitfahrerRouten: const [
          MitfahrerRouteInfo(
            mitfahrerId: 'p_m1',
            reihenfolge: 1,
            vonPersonId: 'p_f',
            vonIstFahrer: true,
            entfernungKm: 5.0,
            zeitdauerMinuten: 8,
          ),
        ],
      );

      // 1. Abgeschlossene Monate im Zeitraum sind nur 09/2026 und 10/2026 (nicht 11/2026 oder 12/2026)
      expect(fg.getAbgeschlosseneMonateImZeitraum(now: refDate),
          ['09/2026', '10/2026']);

      // 2. Automatische Berechnung für laufenden/zukünftigen Monat wird NICHT erstellt
      final autoFuture = await api.calculateAbrechnungForFahrgemeinschaft(
        fahrgemeinschaft: fg,
        allePersonen: allePersonen,
        monat: '11/2026',
        persist: false,
        isManual: false,
        referenceDate: refDate,
      );
      expect(autoFuture.getAbrechnungForMonat('11/2026'), isNull);

      // 3. ensureCompletedMonthsAbrechnungen legt automatisch nur 09/2026 und 10/2026 an
      final ensured = await api.ensureCompletedMonthsAbrechnungen(
        fahrgemeinschaften: [fg],
        allePersonen: allePersonen,
        persist: false,
        referenceDate: refDate,
      );
      expect(
        ensured.first.monatsAbrechnungen.map((a) => a.monatFormatted).toSet(),
        {'09/2026', '10/2026'},
      );
      expect(ensured.first.getAbrechnungForMonat('11/2026'), isNull);

      // 4. Manuelle Berechnung für 11/2026 (teilweise Zukunft) und 12/2026 (Zukunft) innerhalb des Zeitraums ist MÖGLICH
      final manualNov = await api.calculateAbrechnungForFahrgemeinschaft(
        fahrgemeinschaft: ensured.first,
        allePersonen: allePersonen,
        monat: '11/2026',
        persist: false,
        isManual: true,
        referenceDate: refDate,
      );
      expect(manualNov.getAbrechnungForMonat('11/2026'), isNotNull);

      final manualDec = await api.calculateAbrechnungForFahrgemeinschaft(
        fahrgemeinschaft: manualNov,
        allePersonen: allePersonen,
        monat: '12/2026',
        persist: false,
        isManual: true,
        referenceDate: refDate,
      );
      expect(manualDec.getAbrechnungForMonat('12/2026'), isNotNull);

      // 5. Manuelle Berechnung für 01/2027 (Zukunft & AUSSERHALB des Gültigkeitszeitraums) wird abgelehnt
      expect(
        () => api.calculateAbrechnungForFahrgemeinschaft(
          fahrgemeinschaft: manualDec,
          allePersonen: allePersonen,
          monat: '01/2027',
          persist: false,
          isManual: true,
          referenceDate: refDate,
        ),
        throwsException,
      );

      // 6. Bereinigung löscht vorhandene Monatsabrechnungen, die ganz oder teilweise in der Zukunft liegen (11/2026, 12/2026)
      // und behält abgeschlossene vergangene Monate (09/2026, 10/2026)
      final cleaned = await api.deleteFutureMonatsabrechnungen(
        fahrgemeinschaften: [manualDec],
        persist: false,
        referenceDate: refDate,
      );
      expect(
        cleaned.first.monatsAbrechnungen.map((a) => a.monatFormatted).toSet(),
        {'09/2026', '10/2026'},
      );
      expect(cleaned.first.getAbrechnungForMonat('11/2026'), isNull);
      expect(cleaned.first.getAbrechnungForMonat('12/2026'), isNull);
    });

    testWidgets(
        'Dialog Fahrgemeinschaft zeigt immer die Monatsabrechnung für den letzten abgeschlossenen Monat',
        (tester) async {
      late AuthProvider authProvider;
      late PersonProvider personProvider;
      late FahrgemeinschaftProvider fgProvider;
      late Fahrgemeinschaft testFg;

      final lastCompleted = Fahrgemeinschaft.lastCompletedMonatJahrTuple();
      final lastCompletedStr = Fahrgemeinschaft.formatMonatJahr(
        lastCompleted.monat,
        lastCompleted.jahr,
      );
      final currentStr = Fahrgemeinschaft.currentMonatJahr;
      final lastCompletedStart =
          '01.${lastCompleted.monat.toString().padLeft(2, '0')}.${lastCompleted.jahr}';
      final nextMonthEnd =
          DateTime(DateTime.now().year, DateTime.now().month + 2, 0);
      final nextMonthEndStr =
          '${nextMonthEnd.day.toString().padLeft(2, '0')}.${nextMonthEnd.month.toString().padLeft(2, '0')}.${nextMonthEnd.year}';

      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({
          'is_demo_mode': true,
          'cleaned_future_abrechnungen_v1': true,
        });
        final storage = await StorageService.init();
        final api = ApiService(storage);

        authProvider = AuthProvider(api, storage);
        personProvider = PersonProvider(api);
        fgProvider = FahrgemeinschaftProvider(api);
        // Selbst wenn global ein anderer Monat eingestellt war (z. B. aktueller Monat),
        // muss der Dialog immer mit dem letzten abgeschlossenen Monat starten!
        fgProvider.setAbrechnungsMonat(currentStr);

        final demoUser = AppUser(
          id: 'user_demo_1',
          email: 'max@muster.de',
          username: 'MaxMuster',
          token: 'demo_token',
        );
        await personProvider.fetchPersons(demoUser);

        testFg = Fahrgemeinschaft(
          id: 'fg_dialog_test',
          datumVon: lastCompletedStart,
          datumBis: nextMonthEndStr,
          fahrerId: 'person_demo_1',
          teilnehmerIds: ['person_demo_1', 'person_demo_2'],
          mitfahrerRouten: const [
            MitfahrerRouteInfo(
              mitfahrerId: 'person_demo_2',
              reihenfolge: 1,
              vonPersonId: 'person_demo_1',
              vonIstFahrer: true,
              entfernungKm: 10.0,
              zeitdauerMinuten: 15,
            ),
          ],
        );
        final lastCompletedAbr = testFg.calculateMonatsAbrechnung(
          monat: lastCompletedStr,
          allePersonen: personProvider.persons,
        );
        testFg = testFg.withUpdatedAbrechnung(lastCompletedAbr);
      });

      tester.view.physicalSize = const Size(1200, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: personProvider),
            ChangeNotifierProvider.value(value: fgProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: FahrgemeinschaftDialog(
                existingFahrgemeinschaft: testFg,
                initialReadOnly: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Monatsabrechnung ($lastCompletedStr)'), findsOneWidget);
      expect(find.text('Gesamtkosten / Vergütung Fahrer ($lastCompletedStr)'),
          findsOneWidget);
      expect(find.text('Monatsabrechnung ($currentStr)'), findsNothing);
    });

    test(
        'PersonAdresseZeitraum: zeitliche Adresshistorie, Stichtagsabfrage und automatisches Abschließen bei Adressänderung',
        () async {
      SharedPreferences.setMockInitialValues({'is_demo_mode': true});
      final storage = await StorageService.init();
      final api = ApiService(storage);

      final user = AppUser(
        id: 'u_addr_1',
        email: 'umzug@test.de',
        username: 'UmzugUser',
        token: 'demo_token',
      );

      final created = await api.createPerson(
        token: user.token,
        currentUser: user,
        name: 'Umzug',
        vorname: 'Uwe',
        email: 'umzug@test.de',
        telefonnummer: '0170123',
        adresse: 'Altstraße 1, 10115 Berlin',
        arbeitsplatzAdresse: 'Büroplatz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 10.0,
      );

      expect(created.adressen.length, 1);
      expect(created.adressen.first.adresse, 'Altstraße 1, 10115 Berlin');
      expect(created.adressen.first.datumBis, isEmpty);

      // Adressänderung ab 16.11.2026 -> vorheriger Zeitraum wird automatisch am 15.11.2026 abgeschlossen
      final updated = await api.updatePerson(
        token: user.token,
        currentUser: user,
        id: created.id,
        name: 'Umzug',
        vorname: 'Uwe',
        email: 'umzug@test.de',
        telefonnummer: '0170123',
        adresse: 'Neustraße 99, 12163 Berlin',
        arbeitsplatzAdresse: 'Büroplatz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 18.5,
        adressen: created.adressen,
        adresseGueltigAb: '16.11.2026',
      );

      expect(updated.adressen.length, 2);
      expect(updated.adressen[0].adresse, 'Altstraße 1, 10115 Berlin');
      expect(updated.adressen[0].datumBis, '15.11.2026');
      expect(updated.adressen[1].adresse, 'Neustraße 99, 12163 Berlin');
      expect(updated.adressen[1].datumVon, '16.11.2026');
      expect(updated.adressen[1].datumBis, isEmpty);

      // Stichtagsabfragen
      expect(updated.getAdresseForDate(DateTime(2026, 11, 10)).adresse,
          'Altstraße 1, 10115 Berlin');
      expect(updated.getAdresseForDate(DateTime(2026, 11, 15)).adresse,
          'Altstraße 1, 10115 Berlin');
      expect(updated.getAdresseForDate(DateTime(2026, 11, 16)).adresse,
          'Neustraße 99, 12163 Berlin');
      expect(updated.getAdresseForDate(DateTime(2026, 12, 1)).adresse,
          'Neustraße 99, 12163 Berlin');

      // JSON Roundtrip
      final restored = Person.fromJson(updated.toJson());
      expect(restored.adressen.length, 2);
      expect(restored.getAdresseForDate(DateTime(2026, 11, 10)).adresse,
          'Altstraße 1, 10115 Berlin');
      expect(restored.getAdresseForDate(DateTime(2026, 11, 20)).adresse,
          'Neustraße 99, 12163 Berlin');
    });

    test(
        'Teilnehmer-Zeiträume: Mehrfacheinträge pro Person, Fahrerwechsel, Überschneidungs-Validierung & Option-B-Fahrstrecken',
        () {
      final fahrer1 = Person(
        id: 'p_f1',
        userId: 'u1',
        userEmail: 'f1@test.de',
        name: 'Mustermann',
        vorname: 'Max',
        email: 'f1@test.de',
        telefonnummer: '01701',
        adresse: 'Fahrerweg 1, 10115 Berlin',
        arbeitsplatzAdresse: 'Zielplatz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 20.0,
        kostenProKm: 0.30,
        istFahrer: true,
        istMitfahrer: true,
      );
      final fahrer2 = Person(
        id: 'p_f2',
        userId: 'u2',
        userEmail: 'f2@test.de',
        name: 'Schmidt',
        vorname: 'Anna',
        email: 'f2@test.de',
        telefonnummer: '01702',
        adresse: 'Wechselweg 2, 10117 Berlin',
        arbeitsplatzAdresse: 'Zielplatz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 15.0,
        kostenProKm: 0.40,
        istFahrer: true,
        istMitfahrer: true,
      );
      final mitfahrer = Person(
        id: 'p_m1',
        userId: 'u3',
        userEmail: 'm1@test.de',
        name: 'Becker',
        vorname: 'Lisa',
        email: 'm1@test.de',
        telefonnummer: '01703',
        adresse: 'Altweg 3, 10119 Berlin',
        arbeitsplatzAdresse: 'Zielplatz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 8.0,
        istMitfahrer: true,
        adressen: const [
          PersonAdresseZeitraum(
            id: 'adr_m1_1',
            personId: 'p_m1',
            adresse: 'Altweg 3, 10119 Berlin',
            arbeitsplatzAdresse: 'Zielplatz 1, 10785 Berlin',
            entfernungWohnortArbeitsplatz: 8.0,
            datumVon: '01.10.2026',
            datumBis: '25.10.2026',
          ),
          PersonAdresseZeitraum(
            id: 'adr_m1_2',
            personId: 'p_m1',
            adresse: 'Neuweg 99, 12163 Berlin',
            arbeitsplatzAdresse: 'Zielplatz 1, 10785 Berlin',
            entfernungWohnortArbeitsplatz: 12.0,
            datumVon: '26.10.2026',
            datumBis: '',
          ),
        ],
      );
      final allePersonen = [fahrer1, fahrer2, mitfahrer];

      // Szenario:
      // 01.10.-10.10.: Fahrer Max, Mitfahrer Anna + Lisa
      // 11.10.-15.10.: Fahrer Max, Mitfahrer Anna (Lisa pausiert -> Austritt)
      // 16.10.-20.10.: Fahrer Anna (Fahrerwechsel!), Mitfahrer Max (Lisa noch pausiert)
      // 21.10.-25.10.: Fahrer Anna, Mitfahrer Max + Lisa (Wiedereintritt Lisa!)
      // 26.10.-31.10.: Fahrer Anna, Mitfahrer Max + Lisa (Adresswechsel Lisa!)
      final fg = Fahrgemeinschaft(
        id: 'fg_temp_1',
        datumVon: '01.10.2026',
        datumBis: '31.10.2026',
        fahrerId: 'p_f1',
        teilnehmerListe: const [
          FahrgemeinschaftTeilnehmer(
            id: 't1',
            fahrgemeinschaftId: 'fg_temp_1',
            personId: 'p_f1',
            rolle: 'Fahrer',
            datumVon: '01.10.2026',
            datumBis: '15.10.2026',
          ),
          FahrgemeinschaftTeilnehmer(
            id: 't2',
            fahrgemeinschaftId: 'fg_temp_1',
            personId: 'p_f2',
            rolle: 'Mitfahrer',
            datumVon: '01.10.2026',
            datumBis: '15.10.2026',
          ),
          FahrgemeinschaftTeilnehmer(
            id: 't3',
            fahrgemeinschaftId: 'fg_temp_1',
            personId: 'p_f2',
            rolle: 'Fahrer',
            datumVon: '16.10.2026',
            datumBis: '31.10.2026',
          ),
          FahrgemeinschaftTeilnehmer(
            id: 't4',
            fahrgemeinschaftId: 'fg_temp_1',
            personId: 'p_f1',
            rolle: 'Mitfahrer',
            datumVon: '16.10.2026',
            datumBis: '31.10.2026',
          ),
          FahrgemeinschaftTeilnehmer(
            id: 't5',
            fahrgemeinschaftId: 'fg_temp_1',
            personId: 'p_m1',
            rolle: 'Mitfahrer',
            datumVon: '01.10.2026',
            datumBis: '10.10.2026',
          ),
          FahrgemeinschaftTeilnehmer(
            id: 't6',
            fahrgemeinschaftId: 'fg_temp_1',
            personId: 'p_m1',
            rolle: 'Mitfahrer',
            datumVon: '21.10.2026',
            datumBis: '31.10.2026',
          ),
        ],
      );

      expect(fg.hatMehrereFahrer, isTrue);
      expect(fg.validateTeilnehmerListe(), isEmpty);

      final plan = fg.generateFahrstreckenPlan(allePersonen);
      expect(plan.eintraege.length, 5);

      expect(plan.eintraege[0].strecke.datumVon, '01.10.2026');
      expect(plan.eintraege[0].strecke.datumBis, '10.10.2026');
      expect(plan.eintraege[0].strecke.grund, 'Beginn Fahrgemeinschaft');
      expect(plan.eintraege[0].strecke.fahrerId, 'p_f1');

      expect(plan.eintraege[1].strecke.datumVon, '11.10.2026');
      expect(plan.eintraege[1].strecke.datumBis, '15.10.2026');
      expect(plan.eintraege[1].strecke.grund,
          contains('Ende Mitgliedschaft: Lisa Becker'));

      expect(plan.eintraege[2].strecke.datumVon, '16.10.2026');
      expect(plan.eintraege[2].strecke.datumBis, '20.10.2026');
      expect(plan.eintraege[2].strecke.grund,
          contains('Fahrerwechsel: Max Mustermann → Anna Schmidt'));
      expect(plan.eintraege[2].strecke.fahrerId, 'p_f2');

      expect(plan.eintraege[3].strecke.datumVon, '21.10.2026');
      expect(plan.eintraege[3].strecke.datumBis, '25.10.2026');
      expect(plan.eintraege[3].strecke.grund,
          contains('Beginn Mitgliedschaft: Lisa Becker'));

      expect(plan.eintraege[4].strecke.datumVon, '26.10.2026');
      expect(plan.eintraege[4].strecke.datumBis, '31.10.2026');
      expect(plan.eintraege[4].strecke.grund,
          contains('Adresswechsel: Lisa Becker'));

      // Überschneidungs-Validierung bei doppeltem Fahrerzeitraum
      final fgOverlap = fg.copyWith(
        teilnehmerListe: [
          ...fg.teilnehmerListe,
          const FahrgemeinschaftTeilnehmer(
            id: 't_bad',
            fahrgemeinschaftId: 'fg_temp_1',
            personId: 'p_f2',
            rolle: 'Fahrer',
            datumVon: '10.10.2026',
            datumBis: '20.10.2026',
          ),
        ],
      );
      final warnings = fgOverlap.validateTeilnehmerListe();
      expect(warnings, isNotEmpty);

      // Option B Tabellenblatt-Serialisierung (toSheetRows / fromSheetRows)
      const sampleFs = FahrstreckeZeitraum(
        id: 'fg_temp_1_fs_1',
        fahrgemeinschaftId: 'fg_temp_1',
        datumVon: '01.10.2026',
        datumBis: '10.10.2026',
        grund: 'Beginn Fahrgemeinschaft',
        fahrerId: 'p_f1',
        fahrerName: 'Max Mustermann',
        fahrerAdresse: 'Fahrerweg 1, 10115 Berlin',
        zielAdresse: 'Zielplatz 1, 10785 Berlin',
        mitfahrerRouten: [
          MitfahrerRouteInfo(
            mitfahrerId: 'p_f2',
            reihenfolge: 1,
            vonPersonId: 'p_f1',
            vonPersonName: 'Max Mustermann',
            vonIstFahrer: true,
            vonAdresse: 'Fahrerweg 1, 10115 Berlin',
            nachAdresse: 'Wechselweg 2, 10117 Berlin',
            entfernungKm: 5.0,
            zeitdauerMinuten: 8,
            zeitdauerSekunden: 480,
          ),
          MitfahrerRouteInfo(
            mitfahrerId: 'p_m1',
            reihenfolge: 2,
            vonPersonId: 'p_f2',
            vonPersonName: 'Anna Schmidt',
            vonIstFahrer: false,
            vonAdresse: 'Wechselweg 2, 10117 Berlin',
            nachAdresse: 'Altweg 3, 10119 Berlin',
            entfernungKm: 7.5,
            zeitdauerMinuten: 12,
            zeitdauerSekunden: 720,
          ),
        ],
        letzteEtappeArbeitsplatzKm: 8.0,
        letzteEtappeArbeitsplatzMinuten: 14,
        letzteEtappeArbeitsplatzSekunden: 840,
        gesamtEntfernungKm: 20.5,
        gesamtZeitdauerMinuten: 34,
        signatur: 'sig_123',
        berechnetAm: '2026-10-01T08:00:00Z',
      );

      final optionBRows = sampleFs.toSheetRows(allePersonen: allePersonen);
      // 2 Mitfahrer-Etappen + 1 letzte Etappe zum Arbeitsplatz = 3 Zeilen
      expect(optionBRows.length, 3);
      expect(optionBRows[0]['reihenfolge'], 1);
      expect(optionBRows[0]['nachIstArbeitsplatz'], isFalse);
      expect(optionBRows[1]['reihenfolge'], 2);
      expect(optionBRows[1]['nachIstArbeitsplatz'], isFalse);
      expect(optionBRows[2]['reihenfolge'], 3);
      expect(optionBRows[2]['nachIstArbeitsplatz'], isTrue);
      expect(optionBRows[2]['entfernungKm'], 8.0);

      final restoredFsList = FahrstreckeZeitraum.fromSheetRows(optionBRows);
      expect(restoredFsList.length, 1);
      expect(restoredFsList.first.id, 'fg_temp_1_fs_1');
      expect(restoredFsList.first.grund, 'Beginn Fahrgemeinschaft');
      expect(restoredFsList.first.mitfahrerRouten.length, 2);
      expect(restoredFsList.first.letzteEtappeArbeitsplatzKm, 8.0);
      expect(restoredFsList.first.gesamtEntfernungKm, 20.5);
      expect(restoredFsList.first.signatur, 'sig_123');
    });

    test(
        'Selektive Neuberechnung: Nur betroffene Fahrstreckenzeiträume und Monatsabrechnungen werden nach Änderung neu berechnet',
        () async {
      SharedPreferences.setMockInitialValues({'is_demo_mode': true});
      final storage = await StorageService.init();
      final api = ApiService(storage);

      final fahrer = Person(
        id: 'p_sel_f',
        userId: 'u_f',
        userEmail: 'f@test.de',
        name: 'Fahrer',
        vorname: 'Frank',
        email: 'f@test.de',
        telefonnummer: '01701',
        adresse: 'Alexanderplatz 1, 10178 Berlin',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 10.0,
        kostenProKm: 0.30,
        istFahrer: true,
      );
      final m1 = Person(
        id: 'p_sel_m1',
        userId: 'u_m1',
        userEmail: 'm1@test.de',
        name: 'Schmidt',
        vorname: 'Anna',
        email: 'm1@test.de',
        telefonnummer: '01702',
        adresse: 'Goethestraße 5, 10623 Berlin',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 8.0,
        istMitfahrer: true,
      );
      final m2 = Person(
        id: 'p_sel_m2',
        userId: 'u_m2',
        userEmail: 'm2@test.de',
        name: 'Becker',
        vorname: 'Lisa',
        email: 'm2@test.de',
        telefonnummer: '01703',
        adresse: 'Schlossstraße 10, 12163 Berlin',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 12.0,
        istMitfahrer: true,
      );
      final allePersonen = [fahrer, m1, m2];

      // 1. Initiale Fahrgemeinschaft für 01.10.-30.11.2026 mit Fahrer + M1
      final initialFg = Fahrgemeinschaft(
        id: 'fg_sel_1',
        datumVon: '01.10.2026',
        datumBis: '30.11.2026',
        fahrerId: 'p_sel_f',
        teilnehmerListe: const [
          FahrgemeinschaftTeilnehmer(
            id: 't_f',
            fahrgemeinschaftId: 'fg_sel_1',
            personId: 'p_sel_f',
            rolle: 'Fahrer',
            datumVon: '01.10.2026',
            datumBis: '30.11.2026',
          ),
          FahrgemeinschaftTeilnehmer(
            id: 't_m1',
            fahrgemeinschaftId: 'fg_sel_1',
            personId: 'p_sel_m1',
            rolle: 'Mitfahrer',
            datumVon: '01.10.2026',
            datumBis: '30.11.2026',
          ),
        ],
      );

      final calc1 = await api.calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: initialFg,
        allePersonen: allePersonen,
        persist: false,
      );
      expect(calc1.fahrstrecken.length, 1);
      // Setze festen Zeitstempel auf der ersten Fahrstrecke, um Wiederverwendung nachzuweisen
      const fixedTimestamp = '2026-10-01T09:00:00.000Z';
      final seededFg = calc1.copyWith(
        fahrstrecken: [
          calc1.fahrstrecken.first.copyWith(berechnetAm: fixedTimestamp)
        ],
        monatsAbrechnungen: [
          calc1.calculateMonatsAbrechnung(
              monat: '11/2026', allePersonen: allePersonen),
        ],
      );
      final oldNovCost =
          seededFg.getAbrechnungForMonat('11/2026')!.gesamtKosten;

      // 2. Nachträglicher Beitritt von M2 ab 16.11.2026
      final fgWithNewMember = seededFg.copyWith(
        teilnehmerListe: [
          ...seededFg.teilnehmerListe,
          const FahrgemeinschaftTeilnehmer(
            id: 't_m2',
            fahrgemeinschaftId: 'fg_sel_1',
            personId: 'p_sel_m2',
            rolle: 'Mitfahrer',
            datumVon: '16.11.2026',
            datumBis: '30.11.2026',
          ),
        ],
      );

      final calc2 = await api.calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: fgWithNewMember,
        allePersonen: allePersonen,
        persist: false,
        forceRecalculateAll: false,
      );

      expect(calc2.fahrstrecken.length, 2);
      // Zeitraum 1 (01.10.-15.11.): gleiche Konstellation -> Route wurde wiederverwendet (fixedTimestamp unverändert!)
      expect(calc2.fahrstrecken[0].datumVon, '01.10.2026');
      expect(calc2.fahrstrecken[0].datumBis, '15.11.2026');
      expect(calc2.fahrstrecken[0].berechnetAm, fixedTimestamp);
      // Zeitraum 2 (16.11.-30.11.): neu ermittelt wegen Beitritt Lisa Becker
      expect(calc2.fahrstrecken[1].datumVon, '16.11.2026');
      expect(calc2.fahrstrecken[1].datumBis, '30.11.2026');
      expect(calc2.fahrstrecken[1].grund,
          contains('Beginn Mitgliedschaft: Lisa Becker'));
      expect(calc2.fahrstrecken[1].berechnetAm, isNot(equals(fixedTimestamp)));
      expect(calc2.fahrstrecken[1].mitfahrerRouten.length, 2);

      // Monatsabrechnung 11/2026 wurde automatisch neu berechnet und enthält 2 Teilzeiträume
      final newNovAbr = calc2.getAbrechnungForMonat('11/2026');
      expect(newNovAbr, isNotNull);
      expect(newNovAbr!.hatMehrereTeilzeitraeume, isTrue);
      expect(newNovAbr.teilzeitraeume.length, 2);
      expect(newNovAbr.gesamtKosten, isNot(equals(oldNovCost)));
    });

    test(
        'Zeitliche Monatsabrechnung: untermonatiger Beitritt und Fahrerwechsel innerhalb eines Monats',
        () {
      final fahrerA = Person(
        id: 'p_fa',
        userId: 'u_a',
        userEmail: 'a@test.de',
        name: 'A',
        vorname: 'Anton',
        email: 'a@test.de',
        telefonnummer: '01701',
        adresse: 'Weg A',
        arbeitsplatzAdresse: 'Ziel',
        entfernungWohnortArbeitsplatz: 10.0,
        kostenProKm: 0.30,
        istFahrer: true,
        istMitfahrer: true,
      );
      final fahrerB = Person(
        id: 'p_fb',
        userId: 'u_b',
        userEmail: 'b@test.de',
        name: 'B',
        vorname: 'Berta',
        email: 'b@test.de',
        telefonnummer: '01702',
        adresse: 'Weg B',
        arbeitsplatzAdresse: 'Ziel',
        entfernungWohnortArbeitsplatz: 10.0,
        kostenProKm: 0.40,
        istFahrer: true,
        istMitfahrer: true,
      );
      final mitfahrerC = Person(
        id: 'p_mc',
        userId: 'u_c',
        userEmail: 'c@test.de',
        name: 'C',
        vorname: 'Clara',
        email: 'c@test.de',
        telefonnummer: '01703',
        adresse: 'Weg C',
        arbeitsplatzAdresse: 'Ziel',
        entfernungWohnortArbeitsplatz: 10.0,
        istMitfahrer: true,
      );
      final allePersonen = [fahrerA, fahrerB, mitfahrerC];

      // November 2026 (Mo-Fr, keine Feiertage):
      // Teil 1: 01.11.2026 - 15.11.2026 -> 10 Fahrttage (02..06, 09..13)
      //   Fahrer Anton (0,30 €/km), Mitfahrer Berta (10 km bis Ziel)
      //   Kosten/Tag (Hin+Rück): 0,30 * 10 * 2 = 6,00 € -> 10 Tage = 60,00 € (Berta zahlt 60,00 €)
      // Teil 2: 16.11.2026 - 30.11.2026 -> 11 Fahrttage (16..20, 23..27, 30)
      //   Fahrerwechsel zu Berta (0,40 €/km), Mitfahrer Anton (Strecke 1->2 = 5 km) + Clara (10 km bis Ziel)
      //   Strecke 1 (Anton -> Clara, 5 km, 1 Mitfahrer [Anton]):
      //     Fahrer/Tag: 0,40 * 5 * 2 = 4,00 € -> Anton: 4,00 €/Tag
      //   Strecke 2 (Clara -> Ziel, 10 km, 2 Mitfahrer [Anton, Clara]):
      //     Fahrer/Tag: 0,40 * 10 * 2 = 8,00 € -> Anton: 4,00 €/Tag, Clara: 4,00 €/Tag
      //   Gesamt/Tag Teil 2: 12,00 € -> 11 Tage = 132,00 €
      //   Anton zahlt 8,00 * 11 = 88,00 €, Clara zahlt 4,00 * 11 = 44,00 €
      // Gesamt Monat: 60,00 + 132,00 = 192,00 € (Anton als Fahrer 60 €, Berta als Fahrer 132 €)
      final fg = Fahrgemeinschaft(
        id: 'fg_split_nov',
        datumVon: '01.11.2026',
        datumBis: '30.11.2026',
        fahrerId: 'p_fa',
        fahrstrecken: const [
          FahrstreckeZeitraum(
            id: 'fs_1',
            fahrgemeinschaftId: 'fg_split_nov',
            datumVon: '01.11.2026',
            datumBis: '15.11.2026',
            grund: 'Beginn Fahrgemeinschaft',
            fahrerId: 'p_fa',
            fahrerName: 'Anton A',
            mitfahrerRouten: [
              MitfahrerRouteInfo(
                mitfahrerId: 'p_fb',
                reihenfolge: 1,
                vonPersonId: 'p_fa',
                vonIstFahrer: true,
                entfernungKm: 4.0,
                zeitdauerMinuten: 6,
              ),
            ],
            letzteEtappeArbeitsplatzKm: 10.0,
            gesamtEntfernungKm: 14.0,
            gesamtZeitdauerMinuten: 18,
            berechnetAm: '2026-11-01T08:00:00Z',
          ),
          FahrstreckeZeitraum(
            id: 'fs_2',
            fahrgemeinschaftId: 'fg_split_nov',
            datumVon: '16.11.2026',
            datumBis: '30.11.2026',
            grund:
                'Fahrerwechsel: Anton A → Berta B; Beginn Mitgliedschaft: Clara C',
            fahrerId: 'p_fb',
            fahrerName: 'Berta B',
            mitfahrerRouten: [
              MitfahrerRouteInfo(
                mitfahrerId: 'p_fa',
                reihenfolge: 1,
                vonPersonId: 'p_fb',
                vonIstFahrer: true,
                entfernungKm: 4.0,
                zeitdauerMinuten: 6,
              ),
              MitfahrerRouteInfo(
                mitfahrerId: 'p_mc',
                reihenfolge: 2,
                vonPersonId: 'p_fa',
                vonIstFahrer: false,
                entfernungKm: 5.0,
                zeitdauerMinuten: 8,
              ),
            ],
            letzteEtappeArbeitsplatzKm: 10.0,
            gesamtEntfernungKm: 19.0,
            gesamtZeitdauerMinuten: 26,
            berechnetAm: '2026-11-16T08:00:00Z',
          ),
        ],
      );

      final abr = fg.calculateMonatsAbrechnung(
        monat: '11/2026',
        allePersonen: allePersonen,
      );

      expect(abr.anzahlFahrttage, 21);
      expect(abr.hatMehrereTeilzeitraeume, isTrue);
      expect(abr.hatMehrereFahrer, isTrue);
      expect(abr.gesamtKosten, closeTo(192.0, 0.001));

      expect(abr.fahrerAufteilung.length, 2);
      expect(abr.fahrerAufteilung[0].fahrerId, 'p_fa');
      expect(abr.fahrerAufteilung[0].anzahlFahrttage, 10);
      expect(
          abr.fahrerAufteilung[0].gesamtVerguetungMonat, closeTo(60.0, 0.001));
      expect(abr.fahrerAufteilung[1].fahrerId, 'p_fb');
      expect(abr.fahrerAufteilung[1].anzahlFahrttage, 11);
      expect(
          abr.fahrerAufteilung[1].gesamtVerguetungMonat, closeTo(132.0, 0.001));

      final byId = {for (final m in abr.mitfahrerAufteilung) m.mitfahrerId: m};
      expect(byId['p_fb']!.anzahlFahrttage, 10);
      expect(byId['p_fb']!.gesamtKostenMonat, closeTo(60.0, 0.001));
      expect(byId['p_fa']!.anzahlFahrttage, 11);
      expect(byId['p_fa']!.gesamtKostenMonat, closeTo(88.0, 0.001));
      expect(byId['p_mc']!.anzahlFahrttage, 11);
      expect(byId['p_mc']!.gesamtKostenMonat, closeTo(44.0, 0.001));

      // Summe aller Mitfahreranteile == Summe der Fahrervergütungen == Gesamtkosten
      final sumMitfahrer = abr.mitfahrerAufteilung
          .fold<double>(0.0, (s, m) => s + m.gesamtKostenMonat);
      final sumFahrer = abr.fahrerAufteilung
          .fold<double>(0.0, (s, f) => s + f.gesamtVerguetungMonat);
      expect(sumMitfahrer, closeTo(abr.gesamtKosten, 0.001));
      expect(sumFahrer, closeTo(abr.gesamtKosten, 0.001));
    });

    testWidgets(
        'Dialog Fahrgemeinschaft zeigt mehrere Fahrstreckenzeiträume inkl. Grund sowie Fahrerwechsel-Abrechnung',
        (tester) async {
      late AuthProvider authProvider;
      late PersonProvider personProvider;
      late FahrgemeinschaftProvider fgProvider;
      late Fahrgemeinschaft testFg;

      final lastCompleted = Fahrgemeinschaft.lastCompletedMonatJahrTuple();
      final mStr = lastCompleted.monat.toString().padLeft(2, '0');
      final y = lastCompleted.jahr;
      final lastCompletedStr =
          Fahrgemeinschaft.formatMonatJahr(lastCompleted.monat, y);
      final endDay = DateTime(y, lastCompleted.monat + 1, 0)
          .day
          .toString()
          .padLeft(2, '0');

      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({
          'is_demo_mode': true,
          'cleaned_future_abrechnungen_v1': true,
        });
        final storage = await StorageService.init();
        final api = ApiService(storage);

        authProvider = AuthProvider(api, storage);
        personProvider = PersonProvider(api);
        fgProvider = FahrgemeinschaftProvider(api);

        final demoUser = AppUser(
          id: 'user_demo_1',
          email: 'max@muster.de',
          username: 'MaxMuster',
          token: 'demo_token',
        );
        await personProvider.fetchPersons(demoUser);

        testFg = Fahrgemeinschaft(
          id: 'fg_dialog_multi_fs',
          datumVon: '01.$mStr.$y',
          datumBis: '$endDay.$mStr.$y',
          fahrerId: 'person_demo_1',
          teilnehmerListe: [
            FahrgemeinschaftTeilnehmer(
              id: 't1',
              fahrgemeinschaftId: 'fg_dialog_multi_fs',
              personId: 'person_demo_1',
              rolle: 'Fahrer',
              datumVon: '01.$mStr.$y',
              datumBis: '15.$mStr.$y',
            ),
            FahrgemeinschaftTeilnehmer(
              id: 't2',
              fahrgemeinschaftId: 'fg_dialog_multi_fs',
              personId: 'person_demo_2',
              rolle: 'Mitfahrer',
              datumVon: '01.$mStr.$y',
              datumBis: '15.$mStr.$y',
            ),
            FahrgemeinschaftTeilnehmer(
              id: 't3',
              fahrgemeinschaftId: 'fg_dialog_multi_fs',
              personId: 'person_demo_2',
              rolle: 'Fahrer',
              datumVon: '16.$mStr.$y',
              datumBis: '$endDay.$mStr.$y',
            ),
            FahrgemeinschaftTeilnehmer(
              id: 't4',
              fahrgemeinschaftId: 'fg_dialog_multi_fs',
              personId: 'person_demo_1',
              rolle: 'Mitfahrer',
              datumVon: '16.$mStr.$y',
              datumBis: '$endDay.$mStr.$y',
            ),
          ],
          fahrstrecken: [
            FahrstreckeZeitraum(
              id: 'fs_ui_1',
              fahrgemeinschaftId: 'fg_dialog_multi_fs',
              datumVon: '01.$mStr.$y',
              datumBis: '15.$mStr.$y',
              grund: 'Beginn Fahrgemeinschaft',
              fahrerId: 'person_demo_1',
              fahrerName: 'Max Mustermann',
              mitfahrerRouten: const [
                MitfahrerRouteInfo(
                  mitfahrerId: 'person_demo_2',
                  reihenfolge: 1,
                  vonPersonId: 'person_demo_1',
                  vonIstFahrer: true,
                  entfernungKm: 6.0,
                  zeitdauerMinuten: 10,
                ),
              ],
              letzteEtappeArbeitsplatzKm: 10.0,
              gesamtEntfernungKm: 16.0,
              gesamtZeitdauerMinuten: 24,
              berechnetAm: '2026-10-01T08:00:00Z',
            ),
            FahrstreckeZeitraum(
              id: 'fs_ui_2',
              fahrgemeinschaftId: 'fg_dialog_multi_fs',
              datumVon: '16.$mStr.$y',
              datumBis: '$endDay.$mStr.$y',
              grund: 'Fahrerwechsel: Max Mustermann → Anna Schmidt',
              fahrerId: 'person_demo_2',
              fahrerName: 'Anna Schmidt',
              mitfahrerRouten: const [
                MitfahrerRouteInfo(
                  mitfahrerId: 'person_demo_1',
                  reihenfolge: 1,
                  vonPersonId: 'person_demo_2',
                  vonIstFahrer: true,
                  entfernungKm: 6.0,
                  zeitdauerMinuten: 10,
                ),
              ],
              letzteEtappeArbeitsplatzKm: 12.0,
              gesamtEntfernungKm: 18.0,
              gesamtZeitdauerMinuten: 26,
              berechnetAm: '2026-10-16T08:00:00Z',
            ),
          ],
        );

        final abr = testFg.calculateMonatsAbrechnung(
          monat: lastCompletedStr,
          allePersonen: personProvider.persons,
        );
        testFg = testFg.withUpdatedAbrechnung(abr);
      });

      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: personProvider),
            ChangeNotifierProvider.value(value: fgProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: FahrgemeinschaftDialog(
                existingFahrgemeinschaft: testFg,
                initialReadOnly: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Zeitliche Fahrstrecken (2)'), findsOneWidget);
      expect(find.textContaining('Grund: Beginn Fahrgemeinschaft'),
          findsOneWidget);
      expect(
          find.textContaining(
              'Grund: Fahrerwechsel: Max Mustermann → Anna Schmidt'),
          findsOneWidget);
      expect(
          find.text(
              'Vergütung je Fahrer (Fahrerwechsel im Monat $lastCompletedStr):'),
          findsOneWidget);
      expect(find.text('Teilzeiträume im Monat (2 verschiedene Fahrstrecken):'),
          findsOneWidget);
    });

    test(
        'Adresswechsel einer Person löst selektive Neuberechnung betroffener Fahrgemeinschaften & Monatsabrechnungen aus',
        () async {
      SharedPreferences.setMockInitialValues({'is_demo_mode': true});
      final storage = await StorageService.init();
      final api = ApiService(storage);

      final fahrer = Person(
        id: 'p_adr_f',
        userId: 'u_f',
        userEmail: 'f@test.de',
        name: 'Mustermann',
        vorname: 'Max',
        email: 'f@test.de',
        telefonnummer: '01701',
        adresse: 'Alexanderplatz 1, 10178 Berlin',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 10.0,
        kostenProKm: 0.30,
        istFahrer: true,
      );
      final mitfahrerVorher = Person(
        id: 'p_adr_m',
        userId: 'u_m',
        userEmail: 'm@test.de',
        name: 'Schmidt',
        vorname: 'Anna',
        email: 'm@test.de',
        telefonnummer: '01702',
        adresse: 'Altstraße 1, 10115 Berlin',
        arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
        entfernungWohnortArbeitsplatz: 8.0,
        istMitfahrer: true,
        adressen: const [
          PersonAdresseZeitraum(
            id: 'a1',
            personId: 'p_adr_m',
            adresse: 'Altstraße 1, 10115 Berlin',
            arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
            entfernungWohnortArbeitsplatz: 8.0,
            datumVon: '01.10.2026',
            datumBis: '',
          ),
        ],
      );

      final initialFg = await api.calculateOptimalRouteForFahrgemeinschaft(
        fahrgemeinschaft: Fahrgemeinschaft(
          id: 'fg_adr_1',
          datumVon: '01.10.2026',
          datumBis: '30.11.2026',
          fahrerId: 'p_adr_f',
          teilnehmerIds: ['p_adr_f', 'p_adr_m'],
        ),
        allePersonen: [fahrer, mitfahrerVorher],
        persist: false,
      );
      const fixedTs = '2026-10-01T07:00:00.000Z';
      final seededFg = initialFg.copyWith(
        fahrstrecken: [
          initialFg.fahrstrecken.first.copyWith(berechnetAm: fixedTs)
        ],
        monatsAbrechnungen: [
          initialFg.calculateMonatsAbrechnung(
              monat: '11/2026', allePersonen: [fahrer, mitfahrerVorher]),
        ],
      );

      // Unbeteiligte Fahrgemeinschaft darf NICHT angefasst werden
      final unrelatedFg = Fahrgemeinschaft(
        id: 'fg_unrelated',
        datumVon: '01.10.2026',
        datumBis: '30.11.2026',
        fahrerId: 'p_adr_f',
        teilnehmerIds: ['p_adr_f'],
      );

      // Anna zieht am 16.11.2026 um (neue Adresse + andere Entfernung zum Arbeitsplatz: 16 km statt 8 km)
      final mitfahrerNachher = mitfahrerVorher.copyWith(
        adresse: 'Neustraße 50, 12163 Berlin',
        entfernungWohnortArbeitsplatz: 16.0,
        adressen: const [
          PersonAdresseZeitraum(
            id: 'a1',
            personId: 'p_adr_m',
            adresse: 'Altstraße 1, 10115 Berlin',
            arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
            entfernungWohnortArbeitsplatz: 8.0,
            datumVon: '01.10.2026',
            datumBis: '15.11.2026',
          ),
          PersonAdresseZeitraum(
            id: 'a2',
            personId: 'p_adr_m',
            adresse: 'Neustraße 50, 12163 Berlin',
            arbeitsplatzAdresse: 'Potsdamer Platz 1, 10785 Berlin',
            entfernungWohnortArbeitsplatz: 16.0,
            datumVon: '16.11.2026',
            datumBis: '',
          ),
        ],
      );

      final updatedList =
          await api.recalculateAffectedFahrgemeinschaftenForPerson(
        personId: 'p_adr_m',
        fahrgemeinschaften: [seededFg, unrelatedFg],
        allePersonen: [fahrer, mitfahrerNachher],
        persist: false,
      );

      final updatedFg = updatedList.firstWhere((f) => f.id == 'fg_adr_1');
      expect(updatedFg.fahrstrecken.length, 2);
      // Zeitraum vor Umzug (01.10.-15.11.) behält unveränderten Berechnungszeitstempel
      expect(updatedFg.fahrstrecken[0].datumVon, '01.10.2026');
      expect(updatedFg.fahrstrecken[0].datumBis, '15.11.2026');
      expect(updatedFg.fahrstrecken[0].berechnetAm, fixedTs);
      // Zeitraum ab Umzug (16.11.-30.11.) wurde neu berechnet mit Grund Adresswechsel
      expect(updatedFg.fahrstrecken[1].datumVon, '16.11.2026');
      expect(updatedFg.fahrstrecken[1].datumBis, '30.11.2026');
      expect(updatedFg.fahrstrecken[1].grund,
          contains('Adresswechsel: Anna Schmidt'));
      expect(updatedFg.fahrstrecken[1].berechnetAm, isNot(equals(fixedTs)));

      // Monatsabrechnung 11/2026 wurde aktualisiert:
      // 10 Tage à 8 km * 2 * 0,30 € = 48,00 € + 11 Tage à 16 km * 2 * 0,30 € = 105,60 € -> 153,60 €
      final abrNov = updatedFg.getAbrechnungForMonat('11/2026');
      expect(abrNov, isNotNull);
      expect(abrNov!.teilzeitraeume.length, 2);
      expect(abrNov.gesamtKosten, closeTo(48.0 + 105.6, 0.01));
    });
  });
}
