# 🚗 Mitfahren – Fahrgemeinschafts-, Personen- & Benutzerverwaltung

<div align="center">

[![Build & Release](https://github.com/FranzPolzer16/Mitfahren/actions/workflows/release.yml/badge.svg)](https://github.com/FranzPolzer16/Mitfahren/actions/workflows/release.yml)
[![Latest Release](https://img.shields.io/github/v/release/FranzPolzer16/Mitfahren?label=Release&logo=github)](https://github.com/FranzPolzer16/Mitfahren/releases/latest)
[![Plattformen](https://img.shields.io/badge/Plattformen-Android%20%7C%20iOS%20%7C%20Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Web-02569B?logo=flutter)](https://github.com/FranzPolzer16/Mitfahren/releases/latest)

</div>

Eine vollständige Multi-Plattform-Anwendung mit **Flutter** (Android, iOS, Windows, macOS, Linux & Web) und einem **Google Apps Script Backend** (inkl. Google Sheets Datenbank) zur Organisation von Fahrgemeinschaften, Personendaten und automatischen Monatsabrechnungen.

---

## 🚀 Aktuelles Release & Direkt-Downloads

<!-- LATEST_RELEASE_START -->
**Version `v1.0.0` (Build `+1` – Stand: 06.12.2026)**

Mit der Version 1.0.0 startet „Mitfahren“ als plattformübergreifende Lösung für die Organisation von Fahrgemeinschaften und die automatisierte monatliche Kostenabrechnung. Die App bietet eine sichere Benutzerverwaltung, detaillierte Kfz-Datenpflege und eine intelligente Abrechnungslogik auf Basis von Google Sheets.
<!-- LATEST_RELEASE_END -->

| Plattform | Direkt-Download (aktuellstes Release) | Hinweis |
| :--- | :--- | :--- |
| 🤖 **Android** | [Mitfahren-android.apk](https://github.com/FranzPolzer16/Mitfahren/releases/latest/download/Mitfahren-android.apk) | Direkt auf dem Smartphone installieren |
| 🍏 **iOS** | [Mitfahren-ios.ipa](https://github.com/FranzPolzer16/Mitfahren/releases/latest/download/Mitfahren-ios.ipa) | Unsigniertes `.ipa` für SideStore / AltStore / TrollStore |
| 🪟 **Windows** | [Mitfahren-windows.zip](https://github.com/FranzPolzer16/Mitfahren/releases/latest/download/Mitfahren-windows.zip) | Entpacken und `mitfahren.exe` starten |
| 🍎 **macOS** | [Mitfahren-macos.zip](https://github.com/FranzPolzer16/Mitfahren/releases/latest/download/Mitfahren-macos.zip) | Entpacken und `mitfahren.app` starten |
| 🐧 **Linux** | [Mitfahren-linux.tar.gz](https://github.com/FranzPolzer16/Mitfahren/releases/latest/download/Mitfahren-linux.tar.gz) | `tar -xzf` entpacken und `./mitfahren` starten |
| 🌐 **Web** | [Mitfahren-web.zip](https://github.com/FranzPolzer16/Mitfahren/releases/latest/download/Mitfahren-web.zip) | Fertiges Web-Bundle für statisches Hosting |

👉 Alle Versionen, Prüfsummen (`SHA256SUMS.txt`) und Details findest du unter **[GitHub Releases](https://github.com/FranzPolzer16/Mitfahren/releases)**.

---

## 🌟 Funktionsumfang

1. **Benutzerverwaltung:**
   - Registrierung & Anmeldung mit `E-Mail`, `Passwort` (SHA-256 mit Salt gesichert) und `Benutzer-Name`.
   - Sichere Authentifizierung mittels Token.

2. **Personendatensätze & Kfz-Verwaltung:**
   - Felder: `Name`, `Vorname`, `Geschlecht` (männlich, weiblich, divers – direkt nach Vorname), `E-Mail`, `Telefonnummer`, `Adresse (Wohnort)`, `Adresse des Arbeitsplatzes`, `Entfernung zwischen Wohnort und Arbeitsplatz` (in km), zeitliche Adresshistorie, `Mein Kfz` (`Marke`, `Typ`, `Zusatz`, `Baujahr`, `Kennzeichen`, `Anzahl der Personen, die ich mitnehmen kann`, `Kosten pro KM`) sowie die `Rollen` (`Fahrer`, `Mitfahrer` – beide Rollen können gleichzeitig aktiv sein).
   - **Jeder Benutzer kann für sich einen Personendatensatz anlegen.**
   - **Jeder Benutzer kann alle Personendatensätze einsehen.**
   - **Ein Benutzer kann AUSSCHLIESSLICH seinen eigenen Personendatensatz ändern.** Versuche, fremde Datensätze zu bearbeiten, werden serverseitig und clientseitig strikt abgewiesen.

3. **Fahrgemeinschaften & Monatsabrechnung:**
   - Verwaltung von Fahrgemeinschaften mit Zeiträumen, Fahrerwechseln und optimaler Mitfahrer-Reihenfolge.
   - Automatische Berechnung der **Monatsabrechnung (`MM/JJJJ`)** für abgeschlossene Monate nach Werktagen (Mo–Fr ohne Feiertage) inkl. Hin- & Rückfahrt und fairer Kostenaufteilung.

4. **Backend:**
   - Vollständig in **Google Apps Script** mit `doGet` und `doPost` implementiert (`google_apps_script/Code.gs`).
   - Speicherung der Daten in eigenen Google Sheets Tabellenblättern (`Users`, `Persons`, `Sessions`, `Fahrgemeinschaften`, `Teilnehmer`, `Monatsabrechnungen`).
   - Automatische Initialisierung und Migration der Tabellenblätter beim ersten Start.

5. **Multiplattform-UI & Demo-Modus:**
   - **Desktop & Web:** Responsives Design für große Bildschirme in moderner Material-3-Optik.
   - **Mobil (Android & iOS):** Native Bedienung, optimiert für Touchscreens.
   - **Integrierter Demo-Modus:** Ermöglicht sofortiges Ausprobieren der gesamten Anwendung direkt nach dem Start (auch ohne vorherige Google Apps Script Bereitstellung).

---

## 📁 Projektstruktur

```text
Mitfahren/
├── .github/
│   ├── workflows/release.yml           # Paralleler Multi-Plattform Build & Release Workflow
│   ├── scripts/generate_release_notes.dart # KI-gestützte Release-Notes (Gemini + Git-Fallback)
│   └── templates/INSTALLATION.md       # Download- & Installationshinweise für Releases
├── google_apps_script/
│   ├── Code.gs                         # Server-Code mit doGet(e) und doPost(e)
│   └── README.md                       # Schritt-für-Schritt Anleitung zur GAS-Bereitstellung
├── lib/
│   ├── main.dart                       # Einstiegspunkt & App-Konfiguration
│   ├── models/
│   │   ├── user.dart                   # Benutzer-Datenmodell
│   │   ├── person.dart                 # Personen- & Adresszeitraum-Modell
│   │   └── fahrgemeinschaft.dart       # Fahrgemeinschaften, Routen & Monatsabrechnung
│   ├── services/
│   │   ├── api_service.dart            # HTTP-Kommunikation mit Google Apps Script & Demo-DB
│   │   └── storage_service.dart        # Lokale Speicherung (Preferences, Token, URL)
│   ├── providers/
│   │   ├── auth_provider.dart          # Login-, Registrierungs- & Session-Zustand
│   │   ├── person_provider.dart        # Verwaltung & Filterung aller Personendatensätze
│   │   ├── fahrgemeinschaft_provider.dart # Verwaltung der Fahrgemeinschaften & Abrechnungen
│   │   └── settings_provider.dart      # GAS-URL & Demo-Modus Verwaltung
│   └── views/
│       ├── auth/                       # Anmelde- und Registrierungsmaske
│       ├── persons/                    # Personenliste, Detailansicht & Bearbeitung
│       ├── fahrgemeinschaften/         # Fahrgemeinschafts-Übersicht & Dialoge
│       └── settings/                   # Konfiguration der Web-App URL & Demo-Modus
├── test/
│   └── widget_test.dart                # Umfangreiche Modell-, Berechtigungs- & Abrechnungstests
└── pubspec.yaml                        # Abhängigkeiten & zentrale Versionsnummer (z. B. 1.0.0+1)
```

---

## 🛠 Lokale Entwicklung & Ausführen

```bash
git clone https://github.com/FranzPolzer16/Mitfahren.git
cd Mitfahren
flutter pub get

# Im Browser starten (Flutter Web):
flutter run -d chrome

# Unter Windows / Android starten:
flutter run -d windows
flutter run -d android
```

---

## ⚙️ Google Apps Script Backend einrichten

1. Öffne [Google Sheets](https://sheets.new) und erstelle eine neue Tabelle.
2. Klicke auf **Erweiterungen** → **Apps Script**.
3. Ersetze den Inhalt durch den Code aus [`google_apps_script/Code.gs`](google_apps_script/Code.gs).
4. Klicke auf **Bereitstellen** → **Neue Bereitstellung**:
   - Typ: **Web-App**
   - Ausführen als: **Ich**
   - Wer hat Zugriff: **Jeder**
5. Kopiere die erzeugte Web-App-URL.
6. Öffne in der App oben rechts das **Zahnrad-Symbol** (Einstellungen), trage die URL ein und deaktiviere den Demo-Modus.

Ausführliche Details stehen in [`google_apps_script/README.md`](google_apps_script/README.md).

---

## 🏷 Automatische Releases & Versionierung (`pubspec.yaml`)

Die Release-Pipeline wird zentral über die Zeile `version:` in der [`pubspec.yaml`](pubspec.yaml) gesteuert:

```yaml
version: 1.0.0+1
```

- **Build-Nummer erhöhen (z. B. `1.0.0+1` → `1.0.0+2`):** Es wird **kein neues Release** angelegt – stattdessen werden alle 6 Plattform-Dateien im bestehenden Release `v1.0.0` aktualisiert und ein Build-Update-Hinweis ergänzt.
- **Versionsnummer erhöhen (z. B. `1.0.0+2` → `1.0.1+1` oder `1.1.0+1`):** Es wird automatisch ein **neues GitHub Release** (`v1.0.1`) mit KI-generierten Release Notes, aktualisierter `CHANGELOG.md` und allen neuen Download-Paketen erstellt.
