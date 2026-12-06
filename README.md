# Mitfahren - Personen- & Benutzerverwaltung

Eine vollständige Multi-Plattform-Anwendung mit **Flutter** (Web & Android) und einem **Google Apps Script Backend** (inkl. Google Sheets Datenbank).

---

## 🌟 Funktionsumfang

1. **Benutzerverwaltung:**
   - Registrierung & Anmeldung mit `e-Mail`, `Passwort` (SHA-256 mit Salt gesichert) und `Benutzer-Name`.
   - Sichere Authentifizierung mittels Token.

2. **Personendatensätze:**
   - Felder: `Name`, `Vorname`, `Geschlecht` (männlich, weiblich, divers – direkt nach Vorname), `E-Mail`, `Telefonnummer`, `Adresse (Wohnort)`, `Adresse des Arbeitsplatzes`, `Entfernung zwischen Wohnort und Arbeitsplatz` (in km), `Mein Kfz` (`Marke`, `Typ`, `Zusatz`, `Baujahr`, `Kennzeichen`, `Anzahl der Personen, die ich mitnehmen kann`, `Kosten pro KM`), sowie die `Rollen` (`Fahrer`, `Mitfahrer` – beide Rollen können gleichzeitig aktiv sein).
   - **Jeder Benutzer kann für sich einen Personendatensatz anlegen.**
   - **Jeder Benutzer kann alle Personendatensätze einsehen.**
   - **Ein Benutzer kann AUSSCHLIESSLICH seinen eigenen Personendatensatz ändern.** Versuche, fremde Datensätze zu bearbeiten, werden serverseitig und clientseitig strikt abgewiesen.

3. **Backend:**
   - Vollständig in **Google Apps Script** mit `doGet` und `doPost` implementiert (`google_apps_script/Code.gs`).
   - Speicherung der Daten in eigenen Google Sheets Tabellenblättern (`Users`, `Persons`, `Sessions`, `Fahrgemeinschaften`, `Teilnehmer`, `Monatsabrechnungen`).
   - Automatische Initialisierung und Migration der Tabellenblätter beim ersten Start.

4. **Multiplattform-UI:**
   - **Flutter Web (PC-Browser):** Responsives Design für Desktop-Bildschirme, moderne Material 3 Optik.
   - **Android App:** Native Bedienung, optimiert für Touchscreens und Mobilgeräte.
   - **Integrierter Demo-Modus:** Ermöglicht sofortiges Ausprobieren der gesamten Anwendung direkt nach dem Start (auch ohne vorherige Google Apps Script Bereitstellung).

---

## 📁 Projektstruktur

```
Mitfahren/
├── google_apps_script/
│   ├── Code.gs                # Server-Code mit doGet(e) und doPost(e)
│   └── README.md              # Schritt-für-Schritt Anleitung zur GAS-Bereitstellung
├── lib/
│   ├── main.dart              # Einstiegspunkt & App-Konfiguration
│   ├── models/
│   │   ├── user.dart          # Benutzer-Datenmodell
│   │   └── person.dart        # Personen-Datenmodell
│   ├── services/
│   │   ├── api_service.dart   # HTTP-Kommunikation mit Google Apps Script & Demo-DB
│   │   └── storage_service.dart # Lokale Speicherung (Preferences, Token, URL)
│   ├── providers/
│   │   ├── auth_provider.dart    # Login-, Registrierungs- & Session-Zustand
│   │   ├── person_provider.dart  # Verwaltung & Filterung aller Personendatensätze
│   │   └── settings_provider.dart# GAS-URL & Demo-Modus Verwaltung
│   └── views/
│       ├── auth/
│       │   └── auth_screen.dart        # Anmelde- und Registrierungsmaske
│       ├── persons/
│       │   ├── persons_list_screen.dart# Hauptansicht aller Personendatensätze
│       │   ├── person_edit_screen.dart # Eigenen Datensatz anlegen/bearbeiten
│       │   └── person_detail_dialog.dart# Detailansicht eines Datensatzes
│       └── settings/
│           └── settings_screen.dart    # Konfiguration der Web-App URL & Demo-Modus
├── test/
│   └── widget_test.dart       # Unit- und Logiktests (Serialisierung, Berechtigungen)
└── pubspec.yaml
```

---

## 🚀 Schnelleinstieg & Ausführen

### 1. Im Browser ausführen (Flutter Web)

```bash
cd c:\Antigravity\Mitfahren
flutter run -d chrome
```
*Tipp: Alternativ zu `chrome` kann auch `-d edge` verwendet werden.*

### 2. Als Android App ausführen oder bauen

```bash
cd c:\Antigravity\Mitfahren

# Direkt auf angeschlossenem Gerät / Emulator ausführen:
flutter run -d android

# Oder Debug-APK erstellen:
flutter build apk --debug
```
Die erzeugte APK liegt danach unter:  
`build/app/outputs/flutter-apk/app-debug.apk`

---

## ⚙️ Google Apps Script Backend einrichten

1. Öffnen Sie [Google Sheets](https://sheets.new) und erstellen Sie eine neue Tabelle.
2. Klicken Sie auf **Erweiterungen** -> **Apps Script**.
3. Ersetzen Sie den Inhalt durch den Code aus `google_apps_script/Code.gs`.
4. Klicken Sie auf **Bereitstellen** -> **Neue Bereitstellung**:
   - Typ: **Web-App**
   - Ausführen als: **Ich**
   - Wer hat Zugriff: **Jeder**
5. Kopieren Sie die erzeugte Web-App-URL.
6. Öffnen Sie in der Flutter-App oben rechts das **Zahnrad-Symbol** (Einstellungen), tragen Sie die URL ein und deaktivieren Sie den Demo-Modus.

Ausführliche Details finden Sie in [`google_apps_script/README.md`](google_apps_script/README.md).
