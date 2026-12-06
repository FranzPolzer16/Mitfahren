# Google Apps Script Backend - Anleitung & Bereitstellung

Dieses Verzeichnis enthält den vollständigen Server-Code (`Code.gs`) für das Google Apps Script Backend.

## 📋 Übersicht der Endpunkte & Funktionen

Das Backend implementiert die geforderten `doGet(e)` und `doPost(e)` Schnittstellen:

- **Benutzerverwaltung:**
  - Registrierung mit `email`, `password` (SHA-256 gehasht mit Salt) und `username`.
  - Anmeldung mit E-Mail und Passwort (gibt Session-Token zurück).
  - Sichere Authentifizierung über Session-Tokens.
- **Personenverwaltung:**
  - `getPersons`: Alle authentifizierten Benutzer können **alle** Personendatensätze einsehen.
  - `createPerson`: Jeder Benutzer kann für sich **einen** Personendatensatz anlegen.
  - `updatePerson`: **Sicherheitsprüfung im Backend**: Ein Benutzer kann **ausschließlich** seinen eigenen Personendatensatz bearbeiten. Versuche, fremde Datensätze zu bearbeiten, werden mit einem Fehlercode 403 / Fehlermeldung abgewiesen.
- **Automatische Initialisierung & Tabellenblätter:**
  - Beim ersten Aufruf legt das Skript im Google Spreadsheet automatisch die acht Tabellenblätter mit den passenden Spalten an (inkl. idempotenter Migration bestehender Daten):
    1. `Users` – Benutzerkonten
    2. `Persons` – Personenstammdaten (aktuelle Adresse, Kosten/km etc.)
    3. `PersonAdressen` – Zeitlich abgegrenzte Adresshistorie pro Person (`datumVon`, `datumBis`, Wohn-/Arbeitsplatzadresse, Entfernung)
    4. `Sessions` – Anmelde-Sessions
    5. `Fahrgemeinschaften` – Stammdaten & Gesamtzeitraum einer Fahrgemeinschaft
    6. `Teilnehmer` – Zeitlich abgegrenzte Zugehörigkeiten pro Person (`rolle` = `Fahrer` oder `Mitfahrer`, `datumVon`, `datumBis`; mehrfache Zeiträume pro Person und Fahrerwechsel möglich)
    7. `Fahrstrecken` – Zeitlich abgegrenzte optimale Fahrstrecken im Option-B-Format (1 Zeile pro Etappe inkl. `datumVon`, `datumBis`, automatisch erzeugtem `grund`, `signatur` für selektive Neuberechnung sowie Etappen bis zum Arbeitsplatz)
    8. `Monatsabrechnungen` – Monatliche Kostenabrechnungen (inkl. `fahrerAufteilung` bei Fahrerwechsel und `teilzeitraeume` bei mehreren Fahrstrecken im selben Monat)

---

## 🚀 Schritt-für-Schritt Bereitstellung (Deployment)

### Schritt 1: Neues Google Spreadsheet erstellen
1. Öffnen Sie im Browser [Google Sheets](https://sheets.new).
2. Benennen Sie die Tabelle **"Mitfahren"** (oben links auf den Dateinamen klicken).

### Schritt 2: Apps Script Editor öffnen
1. Klicken Sie im Menü auf **Erweiterungen** (Extensions) -> **Apps Script**.
2. Benennen Sie das Apps Script Projekt oben links z.B. nach **"Mitfahren Backend"** um.

### Schritt 3: Code einfügen
1. Löschen Sie den vorbereiteten Inhalt in `Code.gs`.
2. Kopieren Sie den gesamten Inhalt der Datei `google_apps_script/Code.gs` und fügen Sie ihn in den Editor ein.
3. Klicken Sie auf das **Speichern-Symbol** (Diskette) oder drücken Sie `Strg + S`.

### Schritt 4: Als Web-App bereitstellen
1. Klicken Sie oben rechts auf den blauen Button **Bereitstellen** (Deploy) -> **Neue Bereitstellung** (New deployment).
2. Klicken Sie links neben *Art auswählen* auf das Zahnrad ⚙️ und wählen Sie **Web-App**.
3. Nehmen Sie folgende Einstellungen vor:
   - **Beschreibung:** z.B. `v1.0`
   - **Ausführen als:** `Ich` (*Execute as: Me*) – wichtig, damit das Skript mit Ihren Rechten auf die Tabelle zugreift!
   - **Wer hat Zugriff:** `Jeder` (*Who has access: Anyone*) – wichtig, damit die Flutter-App (Web und Android) Anfragen senden kann!
4. Klicken Sie auf **Bereitstellen** (Deploy).
5. Gewähren Sie beim ersten Mal die nötigen Berechtigungen (Google-Konto auswählen -> *Erweitert* -> *Zu [Projektname] (unsicher) wechseln* -> *Zulassen*).
6. **Kopieren Sie die erzeugte Web-App-URL** (beginnt mit `https://script.google.com/macros/s/.../exec`).

### Schritt 5: In der Flutter-App einstellen
- Öffnen Sie die Flutter-App.
- Klicken Sie oben rechts auf das **Zahnrad-Symbol** (Einstellungen).
- Fügen Sie die kopierte Web-App-URL in das Feld ein und deaktivieren Sie den "Demo-Modus".
- Klicken Sie auf **Speichern** (oder "Verbindung testen").
- Fertig! Ihre Flutter-App kommuniziert nun live mit Google Apps Script und Google Sheets!
