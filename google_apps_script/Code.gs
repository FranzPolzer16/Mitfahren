/**
 * ==============================================================================
 * Google Apps Script - Backend für Benutzer- & Personenverwaltung
 * ==============================================================================
 * 
 * Funktionalität:
 * - Benutzer-Accounts: e-Mail, Passwort (gehasht mit SHA-256 + Salt), Benutzer-Name
 * - Personendatensätze: Name, Vorname, E-Mail, Telefonnummer, Adresse, Arbeitsplatzadresse, Geschlecht
 * - Jeder Benutzer kann seinen eigenen Personendatensatz anlegen.
 * - Jeder Benutzer kann alle Personendatensätze einsehen.
 * - Ein Benutzer kann AUSSCHLIESSLICH seinen eigenen Personendatensatz ändern.
 * 
 * Enthält doGet(e) und doPost(e) Schnittstellen.
 * Automatische Tabelleninitialisierung (Sheets: 'Users', 'Persons', 'PersonAdressen', 'Sessions',
 * 'Fahrgemeinschaften', 'Teilnehmer', 'Fahrstrecken', 'Monatsabrechnungen').
 */

// Name der Tabellenblätter
var SHEET_USERS = 'Users';
var SHEET_PERSONS = 'Persons';
var SHEET_PERSON_ADRESSEN = 'PersonAdressen';
var SHEET_SESSIONS = 'Sessions';
var SHEET_FAHRGEMEINSCHAFTEN = 'Fahrgemeinschaften';
var SHEET_TEILNEHMER = 'Teilnehmer';
var SHEET_FAHRSTRECKEN = 'Fahrstrecken';
var SHEET_MONATSABRECHNUNGEN = 'Monatsabrechnungen';

/**
 * Initialisiert die Tabellenblätter mit den erforderlichen Spaltenköpfen, falls nicht vorhanden,
 * und stellt sicher, dass der Tabellenname auf 'Mitfahren' gesetzt ist.
 */
function initSheets() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  
  // Tabellenname automatisch auf 'Mitfahren' anpassen, falls 'Mitfahrten' oder Standardname
  try {
    var currentName = ss.getName();
    if (currentName === 'Mitfahrten' || currentName === 'Unbenannte Tabelle' || currentName === 'Untitled spreadsheet') {
      ss.rename('Mitfahren');
    }
    // Falls ein Tabellenblatt (Reiter) 'Mitfahrten' heißt, ebenfalls anpassen
    var sheetMitfahrten = ss.getSheetByName('Mitfahrten');
    if (sheetMitfahrten) {
      sheetMitfahrten.setName('Mitfahren');
    }
  } catch (_) {}
  
  // 1. Users Sheet
  var usersSheet = ss.getSheetByName(SHEET_USERS);
  if (!usersSheet) {
    usersSheet = ss.insertSheet(SHEET_USERS);
    usersSheet.appendRow(['userId', 'email', 'passwordHash', 'salt', 'username', 'createdAt']);
    usersSheet.getRange(1, 1, 1, 6).setFontWeight('bold');
  }
  
  // 2. Persons Sheet
  var personsSheet = ss.getSheetByName(SHEET_PERSONS);
  if (!personsSheet) {
    personsSheet = ss.insertSheet(SHEET_PERSONS);
    personsSheet.appendRow(['id', 'userId', 'userEmail', 'name', 'vorname', 'geschlecht', 'email', 'telefonnummer', 'adresse', 'arbeitsplatzAdresse', 'entfernungWohnortArbeitsplatz', 'kfzMarke', 'kfzTyp', 'kfzZusatz', 'kfzBaujahr', 'fahrzeugtyp', 'kennzeichen', 'anzahlMitfahrer', 'kostenProKm', 'istFahrer', 'istMitfahrer', 'updatedAt']);
    personsSheet.getRange(1, 1, 1, 22).setFontWeight('bold');
  } else {
    // Falls das Sheet schon existiert, Migrationen prüfen
    var requiredCols = ['geschlecht', 'arbeitsplatzAdresse', 'entfernungWohnortArbeitsplatz', 'kfzMarke', 'kfzTyp', 'kfzZusatz', 'kfzBaujahr', 'fahrzeugtyp', 'kennzeichen', 'anzahlMitfahrer', 'kostenProKm', 'istFahrer', 'istMitfahrer'];
    for (var r = 0; r < requiredCols.length; r++) {
      var colName = requiredCols[r];
      var lastCol = personsSheet.getLastColumn();
      if (lastCol > 0) {
        var headers = personsSheet.getRange(1, 1, 1, lastCol).getValues()[0].map(function(h) {
          return String(h).trim();
        });
        var headersLower = headers.map(function(h) { return h.toLowerCase(); });
        if (headersLower.indexOf(colName.toLowerCase()) === -1) {
          if (colName === 'geschlecht' && headersLower.indexOf('vorname') !== -1) {
            var vornameCol1 = headersLower.indexOf('vorname') + 1;
            personsSheet.insertColumnAfter(vornameCol1);
            personsSheet.getRange(1, vornameCol1 + 1).setValue(colName).setFontWeight('bold');
          } else if (colName === 'entfernungWohnortArbeitsplatz' && headersLower.indexOf('arbeitsplatzadresse') !== -1) {
            var arbCol1 = headersLower.indexOf('arbeitsplatzadresse') + 1;
            personsSheet.insertColumnAfter(arbCol1);
            personsSheet.getRange(1, arbCol1 + 1).setValue(colName).setFontWeight('bold');
          } else {
            var updatedAtIndex = headersLower.indexOf('updatedat');
            if (updatedAtIndex !== -1) {
              personsSheet.insertColumnBefore(updatedAtIndex + 1);
              personsSheet.getRange(1, updatedAtIndex + 1).setValue(colName).setFontWeight('bold');
            } else {
              personsSheet.getRange(1, lastCol + 1).setValue(colName).setFontWeight('bold');
            }
          }
          SpreadsheetApp.flush();
        }
      }
    }
    // Sicherstellen, dass 'geschlecht' direkt nach 'vorname' steht (falls bereits an anderer Stelle vorhanden)
    var totalCols = personsSheet.getLastColumn();
    if (totalCols > 0) {
      var curHeaders = personsSheet.getRange(1, 1, 1, totalCols).getValues()[0].map(function(h) {
        return String(h).trim().toLowerCase();
      });
      var idxVorname = curHeaders.indexOf('vorname');
      var idxGeschlecht = curHeaders.indexOf('geschlecht');
      if (idxVorname !== -1 && idxGeschlecht !== -1 && idxGeschlecht !== idxVorname + 1) {
        var destIndex1 = idxGeschlecht > idxVorname ? (idxVorname + 2) : (idxVorname + 1);
        personsSheet.moveColumns(personsSheet.getRange(1, idxGeschlecht + 1, personsSheet.getMaxRows(), 1), destIndex1);
        SpreadsheetApp.flush();
      }
    }
  }
  
  // 2b. PersonAdressen Sheet (zeitlich abgegrenzte Adress-Historie pro Person)
  var personAdressenSheet = ss.getSheetByName(SHEET_PERSON_ADRESSEN);
  if (!personAdressenSheet) {
    personAdressenSheet = ss.insertSheet(SHEET_PERSON_ADRESSEN);
    personAdressenSheet.appendRow([
      'id',
      'personId',
      'personName',
      'adresse',
      'arbeitsplatzAdresse',
      'entfernungWohnortArbeitsplatz',
      'datumVon',
      'datumBis',
      'updatedAt'
    ]);
    personAdressenSheet.getRange(1, 1, 1, 9).setFontWeight('bold');
  }

  // 3. Sessions Sheet
  var sessionsSheet = ss.getSheetByName(SHEET_SESSIONS);
  if (!sessionsSheet) {
    sessionsSheet = ss.insertSheet(SHEET_SESSIONS);
    sessionsSheet.appendRow(['token', 'userId', 'userEmail', 'username', 'createdAt', 'expiresAt']);
    sessionsSheet.getRange(1, 1, 1, 6).setFontWeight('bold');
  }

  // 4. Fahrgemeinschaften Sheet
  var fgSheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
  if (!fgSheet) {
    fgSheet = ss.insertSheet(SHEET_FAHRGEMEINSCHAFTEN);
    fgSheet.appendRow(['id', 'createdByUserId', 'createdByUserEmail', 'datumVon', 'datumBis', 'fahrerId', 'gesamtEntfernungKm', 'gesamtZeitdauerMinuten', 'updatedAt']);
    fgSheet.getRange(1, 1, 1, 9).setFontWeight('bold');
  } else {
    var fgRequiredCols = ['gesamtEntfernungKm', 'gesamtZeitdauerMinuten'];
    for (var f = 0; f < fgRequiredCols.length; f++) {
      var fgColName = fgRequiredCols[f];
      var fgLastCol = fgSheet.getLastColumn();
      if (fgLastCol > 0) {
        var fgHeaders = fgSheet.getRange(1, 1, 1, fgLastCol).getValues()[0].map(function(h) {
          return String(h).trim().toLowerCase();
        });
        if (fgHeaders.indexOf(fgColName.toLowerCase()) === -1) {
          var fgUpdatedIdx = fgHeaders.indexOf('updatedat');
          if (fgUpdatedIdx !== -1) {
            fgSheet.insertColumnBefore(fgUpdatedIdx + 1);
            fgSheet.getRange(1, fgUpdatedIdx + 1).setValue(fgColName).setFontWeight('bold');
          } else {
            fgSheet.getRange(1, fgLastCol + 1).setValue(fgColName).setFontWeight('bold');
          }
          SpreadsheetApp.flush();
        }
      }
    }
  }

  // 5. Teilnehmer Sheet (zeitliche Zugehörigkeit pro Fahrgemeinschaft: Rolle, datumVon, datumBis; Mehrfach-Einträge & Fahrerwechsel möglich)
  var teilnehmerSheet = ss.getSheetByName(SHEET_TEILNEHMER);
  if (!teilnehmerSheet) {
    teilnehmerSheet = ss.insertSheet(SHEET_TEILNEHMER);
    teilnehmerSheet.appendRow([
      'id',
      'fahrgemeinschaftId',
      'personId',
      'personName',
      'rolle',
      'datumVon',
      'datumBis',
      'updatedAt'
    ]);
    teilnehmerSheet.getRange(1, 1, 1, 8).setFontWeight('bold');
  } else {
    var tReqCols = ['datumVon', 'datumBis'];
    for (var tc = 0; tc < tReqCols.length; tc++) {
      var tColName = tReqCols[tc];
      var tLastCol = teilnehmerSheet.getLastColumn();
      if (tLastCol > 0) {
        var tHeaders = teilnehmerSheet.getRange(1, 1, 1, tLastCol).getValues()[0].map(function(h) {
          return String(h).trim().toLowerCase();
        });
        if (tHeaders.indexOf(tColName.toLowerCase()) === -1) {
          var tRolleIdx = tHeaders.indexOf('rolle');
          if (tRolleIdx !== -1) {
            var insertAfterCol = tRolleIdx + 1 + (tColName === 'datumBis' && tHeaders.indexOf('datumvon') !== -1 ? 1 : 0);
            teilnehmerSheet.insertColumnAfter(insertAfterCol);
            teilnehmerSheet.getRange(1, insertAfterCol + 1).setValue(tColName).setFontWeight('bold');
          } else {
            teilnehmerSheet.getRange(1, tLastCol + 1).setValue(tColName).setFontWeight('bold');
          }
          SpreadsheetApp.flush();
        }
      }
    }
  }

  // 5b. Fahrstrecken Sheet (Option B: 1 Zeile pro Etappe/Abschnitt einer zeitlich abgegrenzten optimalen Fahrstrecke)
  var fahrstreckenSheet = ss.getSheetByName(SHEET_FAHRSTRECKEN);
  if (!fahrstreckenSheet) {
    fahrstreckenSheet = ss.insertSheet(SHEET_FAHRSTRECKEN);
    fahrstreckenSheet.appendRow([
      'id',
      'fahrstreckeId',
      'fahrgemeinschaftId',
      'datumVon',
      'datumBis',
      'grund',
      'fahrerId',
      'fahrerName',
      'reihenfolge',
      'personId',
      'personName',
      'vonPersonId',
      'vonPersonName',
      'vonIstFahrer',
      'vonAdresse',
      'nachAdresse',
      'nachIstArbeitsplatz',
      'entfernungKm',
      'zeitdauerMinuten',
      'zeitdauerSekunden',
      'gesamtEntfernungKm',
      'gesamtZeitdauerMinuten',
      'signatur',
      'berechnetAm',
      'updatedAt'
    ]);
    fahrstreckenSheet.getRange(1, 1, 1, 25).setFontWeight('bold');
  }

  // 6. Monatsabrechnungen Sheet (eigenes Tabellenblatt für alle Monatsabrechnungen pro Fahrgemeinschaft & Monat MM/JJJJ)
  var abrechnungenSheet = ss.getSheetByName(SHEET_MONATSABRECHNUNGEN);
  if (!abrechnungenSheet) {
    abrechnungenSheet = ss.insertSheet(SHEET_MONATSABRECHNUNGEN);
    abrechnungenSheet.appendRow([
      'id',
      'fahrgemeinschaftId',
      'monat',
      'monatZahl',
      'jahr',
      'zeitraumVon',
      'zeitraumBis',
      'anzahlFahrttage',
      'anzahlFeiertageWerktags',
      'feiertageListe',
      'fahrerId',
      'fahrerName',
      'kostenProKm',
      'verguetungsStreckeKmEinfach',
      'verguetungsStreckeKmHinUndRueckTag',
      'verguetungFahrerProTag',
      'gesamtKosten',
      'fahrerAufteilung',
      'mitfahrerAufteilung',
      'streckenDetails',
      'teilzeitraeume',
      'berechnetAm',
      'updatedAt'
    ]);
    abrechnungenSheet.getRange(1, 1, 1, 23).setFontWeight('bold');
  } else {
    var abrReqCols = ['fahrerAufteilung', 'teilzeitraeume'];
    for (var ac = 0; ac < abrReqCols.length; ac++) {
      var aColName = abrReqCols[ac];
      var aLastCol = abrechnungenSheet.getLastColumn();
      if (aLastCol > 0) {
        var aHeaders = abrechnungenSheet.getRange(1, 1, 1, aLastCol).getValues()[0].map(function(h) {
          return String(h).trim().toLowerCase();
        });
        if (aHeaders.indexOf(aColName.toLowerCase()) === -1) {
          var aBerIdx = aHeaders.indexOf('berechnetam');
          if (aBerIdx !== -1) {
            abrechnungenSheet.insertColumnBefore(aBerIdx + 1);
            abrechnungenSheet.getRange(1, aBerIdx + 1).setValue(aColName).setFontWeight('bold');
          } else {
            abrechnungenSheet.getRange(1, aLastCol + 1).setValue(aColName).setFontWeight('bold');
          }
          SpreadsheetApp.flush();
        }
      }
    }
  }

  // Automatische Migration bestehender eingebetteter Teilnehmer- und Monatsabrechnungsdaten
  // aus 'Fahrgemeinschaften' in die eigenen Tabellenblätter 'Teilnehmer' und 'Monatsabrechnungen'
  migrateLegacyFahrgemeinschaftData(ss);

  // Automatische Migration bestehender Routen-Spalten aus 'Teilnehmer' -> 'Fahrstrecken' (Option B)
  // sowie initialer Adressen aus 'Persons' -> 'PersonAdressen'
  migrateToTemporalSheetsV2(ss);

  // Einmalige Bereinigung bereits vorhandener Monatsabrechnungen, die ganz oder teilweise in der Zukunft liegen
  cleanupExistingFutureMonatsabrechnungenOnce(ss);
}

/**
 * Liest Personen ohne Rekursion auf initSheets() direkt aus dem Tabellenblatt 'Persons'
 * und gibt eine Map (personId -> Personendaten) zurück.
 */
function readPersonMapRaw(ss) {
  var map = {};
  if (!ss) return map;
  var sheet = ss.getSheetByName(SHEET_PERSONS);
  if (!sheet) return map;
  var data = sheet.getDataRange().getValues();
  if (data.length <= 1) return map;

  var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colId = headers.indexOf('id');
  var colName = headers.indexOf('name');
  var colVorname = headers.indexOf('vorname');
  var colAdresse = headers.indexOf('adresse');
  var colArbeitsplatz = headers.indexOf('arbeitsplatzadresse');
  var colEntfernung = headers.indexOf('entfernungwohnortarbeitsplatz');
  var colKostenProKm = headers.indexOf('kostenprokm');

  var adressenByPerson = getPersonAdressenMap(ss);

  for (var i = 1; i < data.length; i++) {
    var row = data[i];
    var id = String((colId !== -1 ? row[colId] : row[0]) || '').trim();
    if (!id) continue;
    var vorname = String((colVorname !== -1 ? row[colVorname] : '') || '').trim();
    var nachname = String((colName !== -1 ? row[colName] : '') || '').trim();
    var fullName = (vorname + ' ' + nachname).trim() || nachname || vorname;
    map[id] = {
      id: id,
      name: fullName,
      vorname: vorname,
      nachname: nachname,
      adresse: String((colAdresse !== -1 ? row[colAdresse] : '') || '').trim(),
      arbeitsplatzAdresse: String((colArbeitsplatz !== -1 ? row[colArbeitsplatz] : '') || '').trim(),
      entfernungWohnortArbeitsplatz: Number(String((colEntfernung !== -1 ? row[colEntfernung] : 0) || 0).replace(',', '.')) || 0,
      kostenProKm: Number(String((colKostenProKm !== -1 ? row[colKostenProKm] : 0) || 0).replace(',', '.')) || 0,
      adressen: adressenByPerson[id] || []
    };
  }
  return map;
}

/**
 * Liest alle zeitlich abgegrenzten Adressen aus dem Tabellenblatt 'PersonAdressen'
 * und gruppiert sie nach personId (chronologisch nach datumVon sortiert).
 */
function getPersonAdressenMap(ss) {
  var result = {};
  if (!ss) return result;
  var sheet = ss.getSheetByName(SHEET_PERSON_ADRESSEN);
  if (!sheet) return result;
  var data = sheet.getDataRange().getValues();
  if (data.length <= 1) return result;

  var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colId = headers.indexOf('id');
  var colPersonId = headers.indexOf('personid');
  var colAdresse = headers.indexOf('adresse');
  var colArbeitsplatz = headers.indexOf('arbeitsplatzadresse');
  var colEntfernung = headers.indexOf('entfernungwohnortarbeitsplatz');
  var colVon = headers.indexOf('datumvon');
  var colBis = headers.indexOf('datumbis');
  var colUpdated = headers.indexOf('updatedat');

  for (var i = 1; i < data.length; i++) {
    var row = data[i];
    var pId = String((colPersonId !== -1 ? row[colPersonId] : row[1]) || '').trim();
    if (!pId) continue;
    var entry = {
      id: String((colId !== -1 ? row[colId] : (pId + '_adr_' + i)) || '').trim(),
      personId: pId,
      adresse: String((colAdresse !== -1 ? row[colAdresse] : '') || '').trim(),
      arbeitsplatzAdresse: String((colArbeitsplatz !== -1 ? row[colArbeitsplatz] : '') || '').trim(),
      entfernungWohnortArbeitsplatz: Number(String((colEntfernung !== -1 ? row[colEntfernung] : 0) || 0).replace(',', '.')) || 0,
      datumVon: normalizeGermanDateCellServer(colVon !== -1 ? row[colVon] : ''),
      datumBis: normalizeGermanDateCellServer(colBis !== -1 ? row[colBis] : ''),
      updatedAt: String((colUpdated !== -1 ? row[colUpdated] : '') || '')
    };
    if (!result[pId]) result[pId] = [];
    result[pId].push(entry);
  }

  for (var key in result) {
    if (Object.prototype.hasOwnProperty.call(result, key)) {
      result[key].sort(function(a, b) {
        var da = parseGermanOrIsoDateServer(a.datumVon);
        var db = parseGermanOrIsoDateServer(b.datumVon);
        if (!da && !db) return 0;
        if (!da) return -1;
        if (!db) return 1;
        return da.getTime() - db.getTime();
      });
    }
  }
  return result;
}

/**
 * Speichert alle zeitlich abgegrenzten Adressen einer Person im Tabellenblatt 'PersonAdressen'.
 */
function savePersonAdressenForPerson(ss, personId, personName, adressen, timestamp) {
  if (!ss || !personId) return [];
  var sheet = ss.getSheetByName(SHEET_PERSON_ADRESSEN);
  if (!sheet) return [];

  var now = timestamp || new Date().toISOString();
  var data = sheet.getDataRange().getValues();
  if (data.length > 1) {
    var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
    var colPid = headers.indexOf('personid');
    if (colPid === -1) colPid = 1;
    for (var i = data.length - 1; i >= 1; i--) {
      if (String(data[i][colPid] || '').trim() === personId) {
        sheet.deleteRow(i + 1);
      }
    }
  }

  var list = Array.isArray(adressen) ? adressen : [];
  var saved = [];
  for (var a = 0; a < list.length; a++) {
    var item = list[a];
    if (!item) continue;
    var adr = String(item.adresse || '').trim();
    var arb = String(item.arbeitsplatzAdresse || item.arbeitsplatzadresse || '').trim();
    var dist = Number(String(item.entfernungWohnortArbeitsplatz || 0).replace(',', '.')) || 0;
    if (dist <= 0 && adr && arb) {
      var calcKm = calculateDrivingDistanceKm(adr, arb);
      if (calcKm > 0) dist = calcKm;
    }
    var rowObj = {
      id: String(item.id || ('padr_' + Utilities.getUuid())).trim(),
      personId: personId,
      personName: String(personName || '').trim(),
      adresse: adr,
      arbeitsplatzAdresse: arb,
      entfernungWohnortArbeitsplatz: dist,
      datumVon: normalizeGermanDateCellServer(item.datumVon || ''),
      datumBis: normalizeGermanDateCellServer(item.datumBis || ''),
      updatedAt: now
    };
    var nextRow = sheet.getLastRow() + 1;
    sheet.getRange(nextRow, 7, 1, 2).setNumberFormat('@');
    sheet.getRange(nextRow, 1, 1, 9).setValues([[
      rowObj.id,
      rowObj.personId,
      rowObj.personName,
      rowObj.adresse,
      rowObj.arbeitsplatzAdresse,
      rowObj.entfernungWohnortArbeitsplatz,
      rowObj.datumVon,
      rowObj.datumBis,
      rowObj.updatedAt
    ]]);
    saved.push(rowObj);
  }
  return saved;
}

/**
 * Liefert die an einem Stichtag gültige Adresse einer Person (aus 'PersonAdressen' bzw. Stammdaten).
 */
function getPersonAdresseForDateServer(personObj, dateObj) {
  if (!personObj) {
    return { adresse: '', arbeitsplatzAdresse: '', entfernungWohnortArbeitsplatz: 0 };
  }
  var list = Array.isArray(personObj.adressen) ? personObj.adressen : [];
  if (list.length === 0) {
    return {
      adresse: String(personObj.adresse || '').trim(),
      arbeitsplatzAdresse: String(personObj.arbeitsplatzAdresse || '').trim(),
      entfernungWohnortArbeitsplatz: Number(personObj.entfernungWohnortArbeitsplatz) || 0
    };
  }
  var ref = dateObj ? new Date(dateObj.getFullYear(), dateObj.getMonth(), dateObj.getDate()) : new Date();
  var match = null;
  for (var i = 0; i < list.length; i++) {
    var a = list[i];
    var von = parseGermanOrIsoDateServer(a.datumVon);
    var bis = parseGermanOrIsoDateServer(a.datumBis);
    if (von && ref.getTime() < von.getTime()) continue;
    if (bis && ref.getTime() > bis.getTime()) continue;
    match = a;
  }
  if (match) return match;
  var firstVon = parseGermanOrIsoDateServer(list[0].datumVon);
  if (firstVon && ref.getTime() < firstVon.getTime()) return list[0];
  return list[list.length - 1];
}

/**
 * Einmalige/idempotente Migration in die zeitlich abgegrenzten Tabellenblätter
 * 'PersonAdressen', 'Teilnehmer' (datumVon/datumBis) und 'Fahrstrecken' (Option B).
 */
function migrateToTemporalSheetsV2(ss) {
  try {
    // 1. Initiale Einträge in 'PersonAdressen' für Personen anlegen, die dort noch keine Zeile haben
    var pSheet = ss.getSheetByName(SHEET_PERSONS);
    var paSheet = ss.getSheetByName(SHEET_PERSON_ADRESSEN);
    if (pSheet && paSheet) {
      var existingPaMap = getPersonAdressenMap(ss);
      var pData = pSheet.getDataRange().getValues();
      if (pData.length > 1) {
        var ph = pData[0].map(function(h) { return String(h).trim().toLowerCase(); });
        var cId = ph.indexOf('id');
        var cName = ph.indexOf('name');
        var cVor = ph.indexOf('vorname');
        var cAdr = ph.indexOf('adresse');
        var cArb = ph.indexOf('arbeitsplatzadresse');
        var cEnt = ph.indexOf('entfernungwohnortarbeitsplatz');
        var cUpd = ph.indexOf('updatedat');
        var paAdded = false;
        for (var i = 1; i < pData.length; i++) {
          var row = pData[i];
          var pid = String((cId !== -1 ? row[cId] : row[0]) || '').trim();
          if (!pid || (existingPaMap[pid] && existingPaMap[pid].length > 0)) continue;
          var adr = String((cAdr !== -1 ? row[cAdr] : '') || '').trim();
          var arb = String((cArb !== -1 ? row[cArb] : '') || '').trim();
          if (!adr && !arb) continue;
          var fullName = (String((cVor !== -1 ? row[cVor] : '') || '').trim() + ' ' + String((cName !== -1 ? row[cName] : '') || '').trim()).trim();
          var dist = Number(String((cEnt !== -1 ? row[cEnt] : 0) || 0).replace(',', '.')) || 0;
          var upd = String((cUpd !== -1 ? row[cUpd] : '') || new Date().toISOString());
          var nextPaRow = paSheet.getLastRow() + 1;
          paSheet.getRange(nextPaRow, 7, 1, 2).setNumberFormat('@');
          paSheet.getRange(nextPaRow, 1, 1, 9).setValues([[
            'padr_' + pid + '_1',
            pid,
            fullName,
            adr,
            arb,
            dist,
            '',
            '',
            upd
          ]]);
          paAdded = true;
        }
        if (paAdded) SpreadsheetApp.flush();
      }
    }

    // 2. Falls 'Teilnehmer' noch alte Routen-Spalten enthält, Routen nach 'Fahrstrecken' (Option B)
    // migrieren, datumVon/datumBis aus 'Fahrgemeinschaften' ergänzen und alte Routen-Spalten entfernen
    var tSheet = ss.getSheetByName(SHEET_TEILNEHMER);
    var fgSheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
    var fsSheet = ss.getSheetByName(SHEET_FAHRSTRECKEN);
    if (!tSheet || !fgSheet || !fsSheet) return;

    var tData = tSheet.getDataRange().getValues();
    if (tData.length === 0) return;
    var th = tData[0].map(function(h) { return String(h).trim().toLowerCase(); });
    var legacyRouteCols = ['reihenfolge', 'vonpersonid', 'vonpersonname', 'vonistfahrer', 'vonadresse', 'nachadresse', 'entfernungkm', 'zeitdauerminuten', 'zeitdauersekunden'];
    var hasLegacyRouteCols = legacyRouteCols.some(function(col) { return th.indexOf(col) !== -1; });
    if (!hasLegacyRouteCols) return;

    // FG-Zeitraum-Lookup
    var fgInfoMap = {};
    var fgData = fgSheet.getDataRange().getValues();
    if (fgData.length > 1) {
      var fgh = fgData[0].map(function(h) { return String(h).trim().toLowerCase(); });
      var cFgId = fgh.indexOf('id');
      var cFgVon = fgh.indexOf('datumvon');
      var cFgBis = fgh.indexOf('datumbis');
      var cFgFahrer = fgh.indexOf('fahrerid');
      var cFgKm = fgh.indexOf('gesamtentfernungkm');
      var cFgMin = fgh.indexOf('gesamtzeitdauerminuten');
      for (var f = 1; f < fgData.length; f++) {
        var fRow = fgData[f];
        var fId = String((cFgId !== -1 ? fRow[cFgId] : fRow[0]) || '').trim();
        if (!fId) continue;
        fgInfoMap[fId] = {
          datumVon: normalizeGermanDateCellServer(cFgVon !== -1 ? fRow[cFgVon] : fRow[3]),
          datumBis: normalizeGermanDateCellServer(cFgBis !== -1 ? fRow[cFgBis] : fRow[4]),
          fahrerId: String((cFgFahrer !== -1 ? fRow[cFgFahrer] : '') || '').trim(),
          gesamtKm: Number(cFgKm !== -1 ? fRow[cFgKm] : 0) || 0,
          gesamtMin: Number(cFgMin !== -1 ? fRow[cFgMin] : 0) || 0
        };
      }
    }

    var colTVon = th.indexOf('datumvon');
    var colTBis = th.indexOf('datumbis');
    var colTFg = th.indexOf('fahrgemeinschaftid');
    var existingFsMap = getFahrstreckenByFahrgemeinschaftMap(ss);
    var personMap = readPersonMapRaw(ss);
    var legacyTeilnehmerMap = getTeilnehmerByFahrgemeinschaftMap(ss);

    // datumVon/datumBis auf bestehenden Teilnehmer-Zeilen befüllen
    if (tData.length > 1 && colTVon !== -1 && colTBis !== -1) {
      for (var tr = 1; tr < tData.length; tr++) {
        var rowFgId = String((colTFg !== -1 ? tData[tr][colTFg] : tData[tr][1]) || '').trim();
        var fgInfo = fgInfoMap[rowFgId];
        if (!fgInfo) continue;
        if (!String(tData[tr][colTVon] || '').trim() && fgInfo.datumVon) {
          tSheet.getRange(tr + 1, colTVon + 1).setNumberFormat('@').setValue(fgInfo.datumVon);
        }
        if (!String(tData[tr][colTBis] || '').trim() && fgInfo.datumBis) {
          tSheet.getRange(tr + 1, colTBis + 1).setNumberFormat('@').setValue(fgInfo.datumBis);
        }
      }
    }

    // Routen-Einträge nach 'Fahrstrecken' migrieren
    for (var fgKey in legacyTeilnehmerMap) {
      if (!Object.prototype.hasOwnProperty.call(legacyTeilnehmerMap, fgKey)) continue;
      if (existingFsMap[fgKey] && existingFsMap[fgKey].length > 0) continue;
      var fgDataObj = fgInfoMap[fgKey];
      var tGroup = legacyTeilnehmerMap[fgKey];
      if (!fgDataObj || !tGroup) continue;
      if (tGroup.mitfahrerRouten && tGroup.mitfahrerRouten.length > 0) {
        var fIdMigr = tGroup.fahrerId || fgDataObj.fahrerId;
        var fPerson = personMap[fIdMigr] || {};
        var lastM = personMap[tGroup.mitfahrerRouten[tGroup.mitfahrerRouten.length - 1].mitfahrerId] || {};
        var fsObj = {
          id: fgKey + '_fs_1',
          fahrgemeinschaftId: fgKey,
          datumVon: fgDataObj.datumVon,
          datumBis: fgDataObj.datumBis,
          grund: 'Beginn Fahrgemeinschaft',
          fahrerId: fIdMigr,
          fahrerName: fPerson.name || '',
          fahrerAdresse: fPerson.adresse || '',
          zielAdresse: fPerson.arbeitsplatzAdresse || lastM.arbeitsplatzAdresse || '',
          mitfahrerRouten: tGroup.mitfahrerRouten,
          letzteEtappeArbeitsplatzKm: Number(lastM.entfernungWohnortArbeitsplatz) || 0,
          letzteEtappeArbeitsplatzMinuten: 0,
          letzteEtappeArbeitsplatzSekunden: 0,
          gesamtEntfernungKm: fgDataObj.gesamtKm,
          gesamtZeitdauerMinuten: fgDataObj.gesamtMin,
          signatur: '',
          berechnetAm: new Date().toISOString(),
          updatedAt: new Date().toISOString()
        };
        saveFahrstreckenForFahrgemeinschaft(ss, fgKey, [fsObj], personMap, new Date().toISOString());
      }
    }

    // Legacy-Routen-Spalten aus 'Teilnehmer' von rechts nach links entfernen
    var toDelete = legacyRouteCols
      .map(function(c) { return th.indexOf(c); })
      .filter(function(idx) { return idx !== -1; })
      .sort(function(a, b) { return b - a; });
    for (var dIdx = 0; dIdx < toDelete.length; dIdx++) {
      tSheet.deleteColumn(toDelete[dIdx] + 1);
    }
    SpreadsheetApp.flush();
  } catch (err) {
    Logger.log('Hinweis bei Migration V2 (PersonAdressen/Fahrstrecken): ' + err.toString());
  }
}

/**
 * Migriert einmalig eventuell noch in 'Fahrgemeinschaften' eingebettete Spalten
 * ('teilnehmerIds', 'mitfahrerIds', 'mitfahrerRouten', 'monatsAbrechnungen')
 * in die dedizierten Tabellenblätter 'Teilnehmer' und 'Monatsabrechnungen'
 * und entfernt anschließend die redundanten Alt-Spalten aus 'Fahrgemeinschaften'.
 */
function migrateLegacyFahrgemeinschaftData(ss) {
  try {
    var fgSheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
    var teilnehmerSheet = ss.getSheetByName(SHEET_TEILNEHMER);
    var abrechnungenSheet = ss.getSheetByName(SHEET_MONATSABRECHNUNGEN);
    if (!fgSheet || !teilnehmerSheet || !abrechnungenSheet) return;

    var lastCol = fgSheet.getLastColumn();
    if (lastCol <= 0) return;

    var fgData = fgSheet.getDataRange().getValues();
    if (fgData.length === 0) return;

    var headers = fgData[0].map(function(h) { return String(h).trim().toLowerCase(); });
    var colId = headers.indexOf('id');
    var colFahrer = headers.indexOf('fahrerid');
    var colTeilnehmer = headers.indexOf('teilnehmerids');
    var colMitfahrer = headers.indexOf('mitfahrerids');
    var colRouten = headers.indexOf('mitfahrerrouten');
    var colAbrechnungen = headers.indexOf('monatsabrechnungen');
    var colUpdated = headers.indexOf('updatedat');

    var hasLegacyCols = (colTeilnehmer !== -1 || colMitfahrer !== -1 || colRouten !== -1 || colAbrechnungen !== -1);
    if (!hasLegacyCols) return;

    if (fgData.length > 1) {
      var personMap = readPersonMapRaw(ss);
      var existingTeilnehmerMap = getTeilnehmerByFahrgemeinschaftMap(ss);
      var existingAbrMap = getMonatsabrechnungenByFahrgemeinschaftMap(ss);

      for (var i = 1; i < fgData.length; i++) {
        var row = fgData[i];
        var fgId = String((colId !== -1 ? row[colId] : row[0]) || '').trim();
        if (!fgId) continue;

        var fahrerId = String((colFahrer !== -1 ? row[colFahrer] : '') || '').trim();
        var updatedAt = String((colUpdated !== -1 ? row[colUpdated] : '') || new Date().toISOString());

        var teilnehmerIds = colTeilnehmer !== -1
          ? String(row[colTeilnehmer] || '').split(',').map(function(s) { return s.trim(); }).filter(Boolean)
          : [];
        var mitfahrerIds = colMitfahrer !== -1
          ? String(row[colMitfahrer] || '').split(',').map(function(s) { return s.trim(); }).filter(Boolean)
          : [];
        if (mitfahrerIds.length > 0) {
          teilnehmerIds = (fahrerId ? [fahrerId] : []).concat(mitfahrerIds);
        } else if (fahrerId && teilnehmerIds.indexOf(fahrerId) === -1) {
          teilnehmerIds.unshift(fahrerId);
        }

        var mitfahrerRouten = [];
        if (colRouten !== -1 && row[colRouten]) {
          try {
            var parsedR = JSON.parse(String(row[colRouten]));
            if (Array.isArray(parsedR)) mitfahrerRouten = parsedR;
          } catch (_) {}
        }

        // Teilnehmer migrieren, falls für diese Fahrgemeinschaft noch keine Zeilen in 'Teilnehmer' existieren
        if (!existingTeilnehmerMap[fgId] || existingTeilnehmerMap[fgId].teilnehmer.length === 0) {
          if (fahrerId || teilnehmerIds.length > 0 || mitfahrerRouten.length > 0) {
            saveTeilnehmerForFahrgemeinschaft(ss, fgId, fahrerId, teilnehmerIds, mitfahrerRouten, personMap, updatedAt);
          }
        }

        // Monatsabrechnungen migrieren, falls für diese Fahrgemeinschaft noch keine Zeilen in 'Monatsabrechnungen' existieren
        if (colAbrechnungen !== -1 && row[colAbrechnungen]) {
          var monatsAbrechnungen = [];
          try {
            var parsedA = JSON.parse(String(row[colAbrechnungen]));
            if (Array.isArray(parsedA)) monatsAbrechnungen = parsedA;
          } catch (_) {}

          if (monatsAbrechnungen.length > 0 && (!existingAbrMap[fgId] || existingAbrMap[fgId].length === 0)) {
            saveMonatsabrechnungenForFahrgemeinschaft(ss, fgId, monatsAbrechnungen, updatedAt);
          }
        }
      }
    }

    // Nach erfolgreicher Migration die alten eingebetteten Spalten aus 'Fahrgemeinschaften' von rechts nach links entfernen
    var legacyIndices = [colTeilnehmer, colMitfahrer, colRouten, colAbrechnungen]
      .filter(function(idx) { return idx !== -1; })
      .sort(function(a, b) { return b - a; });

    for (var c = 0; c < legacyIndices.length; c++) {
      fgSheet.deleteColumn(legacyIndices[c] + 1);
    }
    SpreadsheetApp.flush();
  } catch (err) {
    Logger.log('Hinweis bei Migration in Teilnehmer/Monatsabrechnungen: ' + err.toString());
  }
}

/**
 * Benennt die Google Tabelle explizit in 'Mitfahren' um.
 * Kann direkt im Apps Script Editor ausgeführt werden (Funktion auswählen -> Ausführen).
 */
function renameSpreadsheetToMitfahren() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var oldName = ss.getName();
  ss.rename('Mitfahren');
  
  // Falls auch ein Tabellenblatt 'Mitfahrten' heißt:
  var sheetMitfahrten = ss.getSheetByName('Mitfahrten');
  if (sheetMitfahrten) {
    sheetMitfahrten.setName('Mitfahren');
  }
  
  // Auch übergeordneten Google Drive Ordner umbenennen, falls er 'Mitfahrten' heißt
  try {
    renameParentFolderToMitfahren();
  } catch (_) {}
  
  Logger.log('Tabelle erfolgreich von "' + oldName + '" in "Mitfahren" umbenannt.');
  return 'Erfolgreich von "' + oldName + '" in "Mitfahren" umbenannt.';
}

/**
 * Benennt den übergeordneten Google Drive Ordner der Tabelle von 'Mitfahrten' in 'Mitfahren' um.
 * Kann direkt im Apps Script Editor ausgeführt werden (Funktion auswählen -> Ausführen).
 */
function renameParentFolderToMitfahren() {
  try {
    var ss = SpreadsheetApp.getActiveSpreadsheet();
    var fileId = ss.getId();
    var file = DriveApp.getFileById(fileId);
    var parents = file.getParents();
    var renamedNames = [];
    
    while (parents.hasNext()) {
      var folder = parents.next();
      var oldName = folder.getName();
      if (oldName === 'Mitfahrten') {
        folder.setName('Mitfahren');
        renamedNames.push('"' + oldName + '" -> "Mitfahren"');
      }
    }
    
    if (renamedNames.length > 0) {
      var msg = 'Übergeordneter Ordner erfolgreich umbenannt: ' + renamedNames.join(', ');
      Logger.log(msg);
      return msg;
    } else {
      var msgNoMatch = 'Kein übergeordneter Ordner mit dem Namen "Mitfahrten" gefunden.';
      Logger.log(msgNoMatch);
      return msgNoMatch;
    }
  } catch (err) {
    Logger.log('Fehler beim Umbenennen des Ordners: ' + err.toString());
    return 'Fehler: ' + err.toString();
  }
}

/**
 * Erzeugt eine JSON-Antwort mit korrekten CORS- und Mime-Headern
 */
function jsonResponse(data) {
  return ContentService.createTextOutput(JSON.stringify(data))
    .setMimeType(ContentService.MimeType.JSON);
}

/**
 * Hash-Funktion für Passwörter (SHA-256 + Salt)
 */
function hashPassword(password, salt) {
  var rawBytes = Utilities.computeDigest(
    Utilities.DigestAlgorithm.SHA_256,
    password + ':' + salt,
    Utilities.Charset.UTF_8
  );
  var hash = '';
  for (var i = 0; i < rawBytes.length; i++) {
    var byteVal = rawBytes[i];
    if (byteVal < 0) byteVal += 256;
    var byteStr = byteVal.toString(16);
    if (byteStr.length == 1) byteStr = '0' + byteStr;
    hash += byteStr;
  }
  return hash;
}

/**
 * Erzeugt einen Zufalls-Token
 */
function generateToken() {
  return Utilities.getUuid() + '-' + Utilities.getUuid();
}

/**
 * Validiert einen Session-Token
 */
function validateSession(token) {
  if (!token) return null;
  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sheet = ss.getSheetByName(SHEET_SESSIONS);
  var data = sheet.getDataRange().getValues();
  var now = new Date().getTime();
  
  for (var i = 1; i < data.length; i++) {
    var rowToken = data[i][0];
    var expiresAt = new Date(data[i][5]).getTime();
    if (rowToken === token) {
      if (now > expiresAt) {
        return null; // Token abgelaufen
      }
      return {
        userId: data[i][1],
        email: data[i][2],
        username: data[i][3]
      };
    }
  }
  return null;
}

/**
 * Erstellt eine neue Session
 */
function createSession(user) {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sheet = ss.getSheetByName(SHEET_SESSIONS);
  var token = generateToken();
  var now = new Date();
  var expires = new Date(now.getTime() + (30 * 24 * 60 * 60 * 1000)); // 30 Tage gültig
  
  sheet.appendRow([
    token,
    user.id,
    user.email,
    user.username,
    now.toISOString(),
    expires.toISOString()
  ]);
  
  return token;
}

/**
 * ==============================================================================
 * doGet(e) - Verarbeitet GET-Anfragen
 * ==============================================================================
 */
function doGet(e) {
  try {
    initSheets();
    var params = e ? e.parameter : {};
    var action = params ? params.action : null;

    if (!action || action === 'ping') {
      return jsonResponse({
        success: true,
        message: 'Google Apps Script Backend ist online und bereit.',
        timestamp: new Date().toISOString()
      });
    }

    // Personen abrufen (auch per GET möglich)
    if (action === 'getPersons') {
      var token = params.token;
      var user = validateSession(token);
      if (!user) {
        return jsonResponse({ success: false, error: 'Nicht authentifiziert. Ungültiger oder abgelaufener Token.' });
      }
      var persons = getAllPersons();
      return jsonResponse({
        success: true,
        persons: persons,
        currentUserEmail: user.email
      });
    }

    // Eigenen Personendatensatz abrufen
    if (action === 'getMyPerson') {
      var token = params.token;
      var user = validateSession(token);
      if (!user) {
        return jsonResponse({ success: false, error: 'Nicht authentifiziert.' });
      }
      var myPerson = getPersonByUserEmail(user.email);
      return jsonResponse({
        success: true,
        person: myPerson
      });
    }

    // Teilnehmer abrufen (optional gefiltert nach fahrgemeinschaftId)
    if (action === 'getTeilnehmer') {
      var tokenT = params.token;
      var userT = validateSession(tokenT);
      if (!userT) {
        return jsonResponse({ success: false, error: 'Nicht authentifiziert.' });
      }
      var fgIdFilterT = String(params.fahrgemeinschaftId || '').trim();
      return jsonResponse({
        success: true,
        teilnehmer: getAllTeilnehmer(fgIdFilterT)
      });
    }

    // Fahrstrecken (Option B) abrufen (optional gefiltert nach fahrgemeinschaftId)
    if (action === 'getFahrstrecken') {
      var tokenFs = params.token;
      var userFs = validateSession(tokenFs);
      if (!userFs) {
        return jsonResponse({ success: false, error: 'Nicht authentifiziert.' });
      }
      var fgIdFilterFs = String(params.fahrgemeinschaftId || '').trim();
      return jsonResponse({
        success: true,
        fahrstrecken: getAllFahrstrecken(fgIdFilterFs)
      });
    }

    // Personen-Adressen abrufen (optional gefiltert nach personId)
    if (action === 'getPersonAdressen') {
      var tokenPa = params.token;
      var userPa = validateSession(tokenPa);
      if (!userPa) {
        return jsonResponse({ success: false, error: 'Nicht authentifiziert.' });
      }
      var pIdFilterPa = String(params.personId || '').trim();
      return jsonResponse({
        success: true,
        personAdressen: getAllPersonAdressen(pIdFilterPa)
      });
    }

    // Monatsabrechnungen abrufen (optional gefiltert nach fahrgemeinschaftId / monat)
    if (action === 'getMonatsabrechnungen') {
      var tokenA = params.token;
      var userA = validateSession(tokenA);
      if (!userA) {
        return jsonResponse({ success: false, error: 'Nicht authentifiziert.' });
      }
      var fgIdFilterA = String(params.fahrgemeinschaftId || '').trim();
      var monatFilterA = String(params.monat || '').trim();
      return jsonResponse({
        success: true,
        monatsAbrechnungen: getAllMonatsabrechnungen(fgIdFilterA, monatFilterA)
      });
    }

    // Google Tabelle umbenennen (von 'Mitfahrten' in 'Mitfahren')
    if (action === 'renameSpreadsheet' || action === 'rename') {
      var msg = renameSpreadsheetToMitfahren();
      return jsonResponse({
        success: true,
        message: msg
      });
    }

    // Übergeordneten Google Drive Ordner umbenennen
    if (action === 'renameFolder' || action === 'renameParentFolder') {
      var folderMsg = renameParentFolderToMitfahren();
      return jsonResponse({
        success: true,
        message: folderMsg
      });
    }

    // Bereits vorhandene Monatsabrechnungen löschen, die ganz oder teilweise in der Zukunft liegen
    if (action === 'deleteFutureMonatsabrechnungen') {
      var deletedCountGet = deleteFutureMonatsabrechnungen();
      return jsonResponse({
        success: true,
        deletedCount: deletedCountGet,
        message: deletedCountGet + ' zukünftige/laufende Monatsabrechnung(en) gelöscht.'
      });
    }

    return jsonResponse({
      success: false,
      error: 'Unbekannte GET-Aktion: ' + action
    });
  } catch (err) {
    return jsonResponse({
      success: false,
      error: 'Serverfehler in doGet: ' + err.toString()
    });
  }
}

/**
 * ==============================================================================
 * doPost(e) - Verarbeitet POST-Anfragen
 * ==============================================================================
 */
function doPost(e) {
  try {
    initSheets();
    
    // Daten auslesen (JSON Body oder URL-Parameter)
    var requestData = {};
    if (e && e.postData && e.postData.contents) {
      try {
        requestData = JSON.parse(e.postData.contents);
      } catch (parseErr) {
        // Falls kein reines JSON, versuche FormData
        requestData = e.parameter || {};
      }
    } else if (e && e.parameter) {
      requestData = e.parameter;
    }

    var action = requestData.action;
    if (!action) {
      return jsonResponse({ success: false, error: 'Parameter "action" fehlt im Request.' });
    }

    // 1. REGISTRIERUNG
    if (action === 'register') {
      return handleRegister(requestData);
    }

    // 2. LOGIN
    if (action === 'login') {
      return handleLogin(requestData);
    }

    // Ab hier: Authentifizierung erforderlich
    var token = requestData.token;
    var currentUser = validateSession(token);
    if (!currentUser) {
      return jsonResponse({
        success: false,
        error: 'Sitzung ungültig oder abgelaufen. Bitte erneut anmelden.'
      });
    }

    // 3. ALLE PERSONEN ABRUFEN
    if (action === 'getPersons') {
      var persons = getAllPersons();
      return jsonResponse({
        success: true,
        persons: persons,
        currentUser: currentUser
      });
    }

    // 3b. ENTFERNUNG ZWISCHEN WOHNORT UND ARBEITSPLATZ BERECHNEN (Google Maps Auto)
    if (action === 'calculateDistance') {
      var origin = (requestData.adresse || '').trim();
      var destination = (requestData.arbeitsplatzAdresse || '').trim();
      var distanceKm = calculateDrivingDistanceKm(origin, destination);
      return jsonResponse({
        success: true,
        entfernungWohnortArbeitsplatz: distanceKm
      });
    }

    // 3c. FEHLENDE ENTFERNUNGEN FÜR ALLE PERSONEN INITIAL BERECHNEN
    if (action === 'ensureMissingDistances') {
      var updatedPersons = getAllPersons();
      return jsonResponse({
        success: true,
        persons: updatedPersons
      });
    }

    // 4. PERSONENDATENSATZ ANLEGEN (für sich selbst)
    if (action === 'createPerson') {
      return handleCreatePerson(currentUser, requestData);
    }

    // 5. EIGENEN PERSONENDATENSATZ BEARBEITEN
    if (action === 'updatePerson') {
      return handleUpdatePerson(currentUser, requestData);
    }

    // 6. SESSION PRÜFEN
    if (action === 'checkAuth') {
      var myPerson = getPersonByUserEmail(currentUser.email);
      return jsonResponse({
        success: true,
        user: currentUser,
        hasPersonRecord: myPerson !== null,
        person: myPerson
      });
    }

    // 7. LOGOUT
    if (action === 'logout') {
      handleLogout(token);
      return jsonResponse({ success: true, message: 'Erfolgreich abgemeldet.' });
    }

    // 8. ALLE FAHRGEMEINSCHAFTEN ABRUFEN
    if (action === 'getFahrgemeinschaften') {
      return jsonResponse({
        success: true,
        fahrgemeinschaften: getAllFahrgemeinschaften()
      });
    }

    // 9. FAHRGEMEINSCHAFT ANLEGEN
    if (action === 'createFahrgemeinschaft') {
      return handleCreateFahrgemeinschaft(currentUser, requestData);
    }

    // 10. FAHRGEMEINSCHAFT AKTUALISIEREN
    if (action === 'updateFahrgemeinschaft') {
      return handleUpdateFahrgemeinschaft(currentUser, requestData);
    }

    // 11. FAHRGEMEINSCHAFT LÖSCHEN
    if (action === 'deleteFahrgemeinschaft') {
      return handleDeleteFahrgemeinschaft(currentUser, requestData);
    }

    // 12. OPTIMALE REIHENFOLGE & ROUTE FÜR EINE FAHRGEMEINSCHAFT BERECHNEN (Google Maps)
    if (action === 'calculateFahrgemeinschaftRoute') {
      return handleCalculateFahrgemeinschaftRoute(currentUser, requestData);
    }

    // 13. OPTIMALE REIHENFOLGE & ROUTE FÜR ALLE FAHRGEMEINSCHAFTEN BERECHNEN
    if (action === 'calculateAllFahrgemeinschaftRoutes') {
      return jsonResponse({
        success: true,
        fahrgemeinschaften: getAllFahrgemeinschaften(true)
      });
    }

    // 14. TEILNEHMER AUS DEM EIGENEN TABELLENBLATT 'Teilnehmer' ABRUFEN
    if (action === 'getTeilnehmer') {
      var fgIdT = String(requestData.fahrgemeinschaftId || '').trim();
      return jsonResponse({
        success: true,
        teilnehmer: getAllTeilnehmer(fgIdT)
      });
    }

    // 14b. FAHRSTRECKEN AUS DEM EIGENEN TABELLENBLATT 'Fahrstrecken' (Option B) ABRUFEN
    if (action === 'getFahrstrecken') {
      var fgIdFs = String(requestData.fahrgemeinschaftId || '').trim();
      return jsonResponse({
        success: true,
        fahrstrecken: getAllFahrstrecken(fgIdFs)
      });
    }

    // 14c. ZEITLICHE PERSONEN-ADRESSEN AUS 'PersonAdressen' ABRUFEN
    if (action === 'getPersonAdressen') {
      var pIdPa = String(requestData.personId || '').trim();
      return jsonResponse({
        success: true,
        personAdressen: getAllPersonAdressen(pIdPa)
      });
    }

    // 15. MONATSABRECHNUNGEN AUS DEM EIGENEN TABELLENBLATT 'Monatsabrechnungen' ABRUFEN
    if (action === 'getMonatsabrechnungen') {
      var fgIdA = String(requestData.fahrgemeinschaftId || '').trim();
      var monatA = String(requestData.monat || '').trim();
      return jsonResponse({
        success: true,
        monatsAbrechnungen: getAllMonatsabrechnungen(fgIdA, monatA)
      });
    }

    // 16. EINZELNE MONATSABRECHNUNG IM TABELLENBLATT 'Monatsabrechnungen' SPEICHERN
    if (action === 'saveMonatsabrechnung') {
      return handleSaveMonatsabrechnung(currentUser, requestData);
    }

    // 17. BEREITS VORHANDENE MONATSABRECHNUNGEN IN DER ZUKUNFT (GANZ ODER TEILWEISE) LÖSCHEN
    if (action === 'deleteFutureMonatsabrechnungen') {
      var deletedCountPost = deleteFutureMonatsabrechnungen();
      return jsonResponse({
        success: true,
        deletedCount: deletedCountPost,
        message: deletedCountPost + ' zukünftige/laufende Monatsabrechnung(en) gelöscht.'
      });
    }

    return jsonResponse({
      success: false,
      error: 'Unbekannte POST-Aktion: ' + action
    });

  } catch (err) {
    return jsonResponse({
      success: false,
      error: 'Serverfehler in doPost: ' + err.toString()
    });
  }
}

/**
 * ==============================================================================
 * Business-Logik Funktionen
 * ==============================================================================
 */

/**
 * Benutzer registrieren
 */
function handleRegister(data) {
  var email = (data.email || '').trim().toLowerCase();
  var password = data.password || '';
  var username = (data.username || '').trim();

  if (!email || !password || !username) {
    return jsonResponse({
      success: false,
      error: 'E-Mail, Passwort und Benutzer-Name müssen angegeben werden.'
    });
  }

  if (email.indexOf('@') === -1 || email.indexOf('.') === -1) {
    return jsonResponse({
      success: false,
      error: 'Ungültige E-Mail-Adresse.'
    });
  }

  if (password.length < 6) {
    return jsonResponse({
      success: false,
      error: 'Das Passwort muss mindestens 6 Zeichen lang sein.'
    });
  }

  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var usersSheet = ss.getSheetByName(SHEET_USERS);
  var usersData = usersSheet.getDataRange().getValues();

  // Prüfen, ob E-Mail bereits existiert
  for (var i = 1; i < usersData.length; i++) {
    if (String(usersData[i][1]).toLowerCase() === email) {
      return jsonResponse({
        success: false,
        error: 'Ein Benutzer mit dieser E-Mail-Adresse existiert bereits.'
      });
    }
  }

  var userId = 'user_' + Utilities.getUuid();
  var salt = Utilities.getUuid().substring(0, 8);
  var passwordHash = hashPassword(password, salt);
  var createdAt = new Date().toISOString();

  usersSheet.appendRow([userId, email, passwordHash, salt, username, createdAt]);

  var userObj = {
    id: userId,
    email: email,
    username: username
  };

  var token = createSession(userObj);

  return jsonResponse({
    success: true,
    message: 'Benutzerkonto erfolgreich angelegt.',
    user: userObj,
    token: token
  });
}

/**
 * Benutzer anmelden
 */
function handleLogin(data) {
  var email = (data.email || '').trim().toLowerCase();
  var password = data.password || '';

  if (!email || !password) {
    return jsonResponse({
      success: false,
      error: 'Bitte E-Mail und Passwort eingeben.'
    });
  }

  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var usersSheet = ss.getSheetByName(SHEET_USERS);
  var usersData = usersSheet.getDataRange().getValues();

  for (var i = 1; i < usersData.length; i++) {
    var rowEmail = String(usersData[i][1]).toLowerCase();
    if (rowEmail === email) {
      var rowHash = usersData[i][2];
      var rowSalt = usersData[i][3];
      var checkHash = hashPassword(password, rowSalt);

      if (rowHash === checkHash) {
        var userObj = {
          id: usersData[i][0],
          email: usersData[i][1],
          username: usersData[i][4]
        };

        var token = createSession(userObj);

        return jsonResponse({
          success: true,
          message: 'Anmeldung erfolgreich.',
          user: userObj,
          token: token
        });
      } else {
        return jsonResponse({
          success: false,
          error: 'Ungültiges Passwort.'
        });
      }
    }
  }

  return jsonResponse({
    success: false,
    error: 'Kein Benutzer mit dieser E-Mail-Adresse gefunden.'
  });
}

/**
 * Logout
 */
function handleLogout(token) {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sheet = ss.getSheetByName(SHEET_SESSIONS);
  var data = sheet.getDataRange().getValues();
  for (var i = 1; i < data.length; i++) {
    if (data[i][0] === token) {
      sheet.deleteRow(i + 1);
      break;
    }
  }
}

/**
 * Ermittelt mit Hilfe von Google Maps (Maps.DirectionFinder.Mode.DRIVING)
 * die Entfernung zwischen Wohnort und Arbeitsplatz für das Auto in Kilometern.
 */
function calculateDrivingDistanceKm(wohnortAdresse, arbeitsplatzAdresse) {
  if (!wohnortAdresse || !arbeitsplatzAdresse) return 0;
  var origin = String(wohnortAdresse).trim();
  var destination = String(arbeitsplatzAdresse).trim();
  if (!origin || !destination) return 0;

  try {
    var directions = Maps.newDirectionFinder()
      .setOrigin(origin)
      .setDestination(destination)
      .setMode(Maps.DirectionFinder.Mode.DRIVING)
      .getDirections();

    if (directions && directions.routes && directions.routes.length > 0) {
      var legs = directions.routes[0].legs;
      if (legs && legs.length > 0 && legs[0].distance && typeof legs[0].distance.value === 'number') {
        // distance.value ist in Metern -> Umrechnung in km auf 1 Nachkommastelle
        var km = Math.round((legs[0].distance.value / 1000) * 10) / 10;
        return km > 0 ? km : 0;
      }
    }
  } catch (err) {
    Logger.log('Fehler bei Google Maps Entfernungsberechnung: ' + err.toString());
  }
  return 0;
}

/**
 * Alle Personendatensätze auslesen.
 * Berechnet beim Abruf für jede Person, bei der noch kein Wert im Feld
 * 'entfernungWohnortArbeitsplatz' enthalten ist, automatisch die Auto-Entfernung
 * über Google Maps und speichert sie in der Tabelle.
 */
function getAllPersons() {
  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sheet = ss.getSheetByName(SHEET_PERSONS);
  var data = sheet.getDataRange().getValues();
  var persons = [];
  if (data.length <= 1) return persons;

  var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colId = headers.indexOf('id');
  var colUserId = headers.indexOf('userid');
  var colUserEmail = headers.indexOf('useremail');
  var colName = headers.indexOf('name');
  var colVorname = headers.indexOf('vorname');
  var colGeschlecht = headers.indexOf('geschlecht');
  var colEmail = headers.indexOf('email');
  var colTelefonnummer = headers.indexOf('telefonnummer');
  var colAdresse = headers.indexOf('adresse');
  var colArbeitsplatz = headers.indexOf('arbeitsplatzadresse');
  var colEntfernung = headers.indexOf('entfernungwohnortarbeitsplatz');
  var colKfzMarke = headers.indexOf('kfzmarke');
  var colKfzTyp = headers.indexOf('kfztyp');
  var colKfzZusatz = headers.indexOf('kfzzusatz');
  var colKfzBaujahr = headers.indexOf('kfzbaujahr');
  var colFahrzeugtyp = headers.indexOf('fahrzeugtyp');
  var colKennzeichen = headers.indexOf('kennzeichen');
  var colAnzahlMitfahrer = headers.indexOf('anzahlmitfahrer');
  var colKostenProKm = headers.indexOf('kostenprokm');
  var colIstFahrer = headers.indexOf('istfahrer');
  var colIstMitfahrer = headers.indexOf('istmitfahrer');
  var colUpdatedAt = headers.indexOf('updatedat');
  var anyDistanceUpdated = false;
  var adressenByPerson = getPersonAdressenMap(ss);

  for (var i = 1; i < data.length; i++) {
    var row = data[i];
    var rawFahrer = colIstFahrer !== -1 ? row[colIstFahrer] : false;
    var rawMitfahrer = colIstMitfahrer !== -1 ? row[colIstMitfahrer] : false;
    var rawEntfernung = colEntfernung !== -1 ? row[colEntfernung] : 0;
    var rawKosten = colKostenProKm !== -1 ? row[colKostenProKm] : 0;
    var adresseVal = String((colAdresse !== -1 ? row[colAdresse] : row[7]) || '').trim();
    var arbeitsplatzVal = String((colArbeitsplatz !== -1 ? row[colArbeitsplatz] : '') || '').trim();
    var parsedEntfernung = Number(String(rawEntfernung).replace(',', '.')) || 0;

    // Falls noch kein Wert im Feld 'Entfernung zum Arbeitsplatz' enthalten ist,
    // Entfernung automatisch per Google Maps für das Auto ermitteln
    if (parsedEntfernung <= 0 && adresseVal && arbeitsplatzVal) {
      var calculatedKm = calculateDrivingDistanceKm(adresseVal, arbeitsplatzVal);
      if (calculatedKm > 0) {
        parsedEntfernung = calculatedKm;
        if (colEntfernung !== -1) {
          sheet.getRange(i + 1, colEntfernung + 1).setValue(calculatedKm);
          anyDistanceUpdated = true;
        }
      }
    }

    var pId = String(colId !== -1 ? row[colId] : row[0] || '');
    persons.push({
      id: pId,
      userId: String(colUserId !== -1 ? row[colUserId] : row[1] || ''),
      userEmail: String(colUserEmail !== -1 ? row[colUserEmail] : row[2] || ''),
      name: String((colName !== -1 ? row[colName] : row[3]) || ''),
      vorname: String((colVorname !== -1 ? row[colVorname] : row[4]) || ''),
      geschlecht: String((colGeschlecht !== -1 ? row[colGeschlecht] : '') || ''),
      email: String((colEmail !== -1 ? row[colEmail] : row[5]) || ''),
      telefonnummer: String((colTelefonnummer !== -1 ? row[colTelefonnummer] : row[6]) || ''),
      adresse: adresseVal,
      arbeitsplatzAdresse: arbeitsplatzVal,
      entfernungWohnortArbeitsplatz: parsedEntfernung,
      adressen: adressenByPerson[pId] || [],
      kfzMarke: String((colKfzMarke !== -1 ? row[colKfzMarke] : '') || ''),
      kfzTyp: String((colKfzTyp !== -1 ? row[colKfzTyp] : '') || ''),
      kfzZusatz: String((colKfzZusatz !== -1 ? row[colKfzZusatz] : '') || ''),
      kfzBaujahr: String((colKfzBaujahr !== -1 ? row[colKfzBaujahr] : '') || ''),
      fahrzeugtyp: String((colFahrzeugtyp !== -1 ? row[colFahrzeugtyp] : '') || ''),
      kennzeichen: String((colKennzeichen !== -1 ? row[colKennzeichen] : '') || ''),
      anzahlMitfahrer: Number(colAnzahlMitfahrer !== -1 ? row[colAnzahlMitfahrer] : 0) || 0,
      kostenProKm: Number(String(rawKosten).replace(',', '.')) || 0,
      istFahrer: rawFahrer === true || String(rawFahrer).toLowerCase() === 'true',
      istMitfahrer: rawMitfahrer === true || String(rawMitfahrer).toLowerCase() === 'true',
      updatedAt: String((colUpdatedAt !== -1 ? row[colUpdatedAt] : row[row.length - 1]) || '')
    });
  }

  if (anyDistanceUpdated) {
    SpreadsheetApp.flush();
  }

  return persons;
}

/**
 * Personendatensatz eines bestimmten Benutzers anhand der Login-E-Mail finden
 */
function getPersonByUserEmail(userEmail) {
  var persons = getAllPersons();
  var target = (userEmail || '').trim().toLowerCase();
  for (var i = 0; i < persons.length; i++) {
    if (persons[i].userEmail.toLowerCase() === target) {
      return persons[i];
    }
  }
  return null;
}

/**
 * Personendatensatz anlegen (jeder User für sich selbst)
 */
function handleCreatePerson(currentUser, data) {
  var name = (data.name || '').trim();
  var vorname = (data.vorname || '').trim();
  var geschlecht = (data.geschlecht || '').trim();
  var email = (data.email || currentUser.email).trim();
  var telefonnummer = (data.telefonnummer || '').trim();
  var adresse = (data.adresse || '').trim();
  var arbeitsplatzAdresse = (data.arbeitsplatzAdresse || data.arbeitsplatzadresse || '').trim();
  var entfernungWohnortArbeitsplatz = Number(String(data.entfernungWohnortArbeitsplatz || 0).replace(',', '.')) || 0;
  var kfzMarke = (data.kfzMarke || '').trim();
  var kfzTyp = (data.kfzTyp || '').trim();
  var kfzZusatz = (data.kfzZusatz || '').trim();
  var kfzBaujahr = (data.kfzBaujahr || '').trim();
  var fahrzeugtyp = (data.fahrzeugtyp || [kfzMarke, kfzTyp, kfzZusatz, kfzBaujahr ? ('Bj. ' + kfzBaujahr) : ''].filter(Boolean).join(' ')).trim();
  var kennzeichen = (data.kennzeichen || '').trim();
  var anzahlMitfahrer = Number(data.anzahlMitfahrer) || 0;
  var kostenProKm = Number(String(data.kostenProKm || 0).replace(',', '.')) || 0;
  var istFahrer = data.istFahrer === true || String(data.istFahrer).toLowerCase() === 'true';
  var istMitfahrer = data.istMitfahrer === true || String(data.istMitfahrer).toLowerCase() === 'true';

  if (!name || !vorname) {
    return jsonResponse({
      success: false,
      error: 'Name und Vorname müssen angegeben werden.'
    });
  }

  // Wenn Wohnort und Arbeitsplatz angegeben sind, Entfernung automatisch per Google Maps ermitteln
  if (adresse && arbeitsplatzAdresse && entfernungWohnortArbeitsplatz <= 0) {
    var autoDistanceKm = calculateDrivingDistanceKm(adresse, arbeitsplatzAdresse);
    if (autoDistanceKm > 0) {
      entfernungWohnortArbeitsplatz = autoDistanceKm;
    }
  }

  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var personsSheet = ss.getSheetByName(SHEET_PERSONS);
  var personsData = personsSheet.getDataRange().getValues();

  // Prüfen, ob für diesen Benutzer bereits ein Personendatensatz existiert
  for (var i = 1; i < personsData.length; i++) {
    var rowUserEmail = String(personsData[i][2]).toLowerCase();
    var rowUserId = String(personsData[i][1]);
    if (rowUserEmail === currentUser.email.toLowerCase() || rowUserId === currentUser.id) {
      return jsonResponse({
        success: false,
        error: 'Sie haben bereits einen Personendatensatz angelegt. Bitte nutzen Sie die Bearbeiten-Funktion.'
      });
    }
  }

  var personId = 'person_' + Utilities.getUuid();
  var now = new Date().toISOString();

  var headers = personsData[0];
  var rowValues = new Array(headers.length);
  for (var c = 0; c < headers.length; c++) {
    var h = String(headers[c]).trim().toLowerCase();
    if (h === 'id') rowValues[c] = personId;
    else if (h === 'userid') rowValues[c] = currentUser.id;
    else if (h === 'useremail') rowValues[c] = currentUser.email;
    else if (h === 'name') rowValues[c] = name;
    else if (h === 'vorname') rowValues[c] = vorname;
    else if (h === 'geschlecht') rowValues[c] = geschlecht;
    else if (h === 'email') rowValues[c] = email;
    else if (h === 'telefonnummer') rowValues[c] = telefonnummer;
    else if (h === 'adresse') rowValues[c] = adresse;
    else if (h === 'arbeitsplatzadresse') rowValues[c] = arbeitsplatzAdresse;
    else if (h === 'entfernungwohnortarbeitsplatz') rowValues[c] = entfernungWohnortArbeitsplatz;
    else if (h === 'kfzmarke') rowValues[c] = kfzMarke;
    else if (h === 'kfztyp') rowValues[c] = kfzTyp;
    else if (h === 'kfzzusatz') rowValues[c] = kfzZusatz;
    else if (h === 'kfzbaujahr') rowValues[c] = kfzBaujahr;
    else if (h === 'fahrzeugtyp') rowValues[c] = fahrzeugtyp;
    else if (h === 'kennzeichen') rowValues[c] = kennzeichen;
    else if (h === 'anzahlmitfahrer') rowValues[c] = anzahlMitfahrer;
    else if (h === 'kostenprokm') rowValues[c] = kostenProKm;
    else if (h === 'istfahrer') rowValues[c] = istFahrer;
    else if (h === 'istmitfahrer') rowValues[c] = istMitfahrer;
    else if (h === 'updatedat') rowValues[c] = now;
    else rowValues[c] = '';
  }

  personsSheet.appendRow(rowValues);

  // Zeitlich abgegrenzte Adressen im Tabellenblatt 'PersonAdressen' speichern
  var fullNameNew = (vorname + ' ' + name).trim();
  var inputAdressenCreate = Array.isArray(data.adressen) && data.adressen.length > 0
    ? data.adressen
    : ((adresse || arbeitsplatzAdresse) ? [{
        id: 'padr_' + Utilities.getUuid(),
        personId: personId,
        adresse: adresse,
        arbeitsplatzAdresse: arbeitsplatzAdresse,
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        datumVon: '',
        datumBis: ''
      }] : []);
  var savedAdressenCreate = savePersonAdressenForPerson(ss, personId, fullNameNew, inputAdressenCreate, now);
  SpreadsheetApp.flush();

  var newPerson = {
    id: personId,
    userId: currentUser.id,
    userEmail: currentUser.email,
    name: name,
    vorname: vorname,
    geschlecht: geschlecht,
    email: email,
    telefonnummer: telefonnummer,
    adresse: adresse,
    arbeitsplatzAdresse: arbeitsplatzAdresse,
    entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
    adressen: savedAdressenCreate,
    kfzMarke: kfzMarke,
    kfzTyp: kfzTyp,
    kfzZusatz: kfzZusatz,
    kfzBaujahr: kfzBaujahr,
    fahrzeugtyp: fahrzeugtyp,
    kennzeichen: kennzeichen,
    anzahlMitfahrer: anzahlMitfahrer,
    kostenProKm: kostenProKm,
    istFahrer: istFahrer,
    istMitfahrer: istMitfahrer,
    updatedAt: now
  };

  return jsonResponse({
    success: true,
    message: 'Personendatensatz erfolgreich angelegt.',
    person: newPerson
  });
}

/**
 * Personendatensatz ändern
 * WICHTIG: Jeder User darf NUR seinen eigenen Personendatensatz ändern!
 */
function handleUpdatePerson(currentUser, data) {
  var personId = (data.id || '').trim();
  var name = (data.name || '').trim();
  var vorname = (data.vorname || '').trim();
  var geschlecht = (data.geschlecht || '').trim();
  var email = (data.email || '').trim();
  var telefonnummer = (data.telefonnummer || '').trim();
  var adresse = (data.adresse || '').trim();
  var arbeitsplatzAdresse = (data.arbeitsplatzAdresse || data.arbeitsplatzadresse || '').trim();
  var entfernungWohnortArbeitsplatz = Number(String(data.entfernungWohnortArbeitsplatz || 0).replace(',', '.')) || 0;
  var kfzMarke = (data.kfzMarke || '').trim();
  var kfzTyp = (data.kfzTyp || '').trim();
  var kfzZusatz = (data.kfzZusatz || '').trim();
  var kfzBaujahr = (data.kfzBaujahr || '').trim();
  var fahrzeugtyp = (data.fahrzeugtyp || [kfzMarke, kfzTyp, kfzZusatz, kfzBaujahr ? ('Bj. ' + kfzBaujahr) : ''].filter(Boolean).join(' ')).trim();
  var kennzeichen = (data.kennzeichen || '').trim();
  var anzahlMitfahrer = Number(data.anzahlMitfahrer) || 0;
  var kostenProKm = Number(String(data.kostenProKm || 0).replace(',', '.')) || 0;
  var istFahrer = data.istFahrer === true || String(data.istFahrer).toLowerCase() === 'true';
  var istMitfahrer = data.istMitfahrer === true || String(data.istMitfahrer).toLowerCase() === 'true';

  if (!personId) {
    return jsonResponse({
      success: false,
      error: 'ID des Personendatensatzes fehlt.'
    });
  }

  if (!name || !vorname) {
    return jsonResponse({
      success: false,
      error: 'Name und Vorname dürfen nicht leer sein.'
    });
  }

  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var personsSheet = ss.getSheetByName(SHEET_PERSONS);
  var personsData = personsSheet.getDataRange().getValues();
  var foundRowIndex = -1;
  var targetRecord = null;

  for (var i = 1; i < personsData.length; i++) {
    if (String(personsData[i][0]) === personId) {
      foundRowIndex = i + 1; // 1-basiert für getRange
      targetRecord = {
        id: String(personsData[i][0]),
        userId: String(personsData[i][1]),
        userEmail: String(personsData[i][2])
      };
      break;
    }
  }

  if (foundRowIndex === -1) {
    return jsonResponse({
      success: false,
      error: 'Personendatensatz mit der ID "' + personId + '" wurde nicht gefunden.'
    });
  }

  // ============================================================================
  // SICHERHEITSPRÜFUNG: Darf der angemeldete Benutzer diesen Datensatz ändern?
  // ============================================================================
  var isOwner = (targetRecord.userEmail.toLowerCase() === currentUser.email.toLowerCase()) ||
                (targetRecord.userId === currentUser.id);

  if (!isOwner) {
    return jsonResponse({
      success: false,
      error: 'Zugriff verweigert: Sie sind nicht der Eigentümer dieses Datensatzes und können nur Ihren eigenen Personendatensatz ändern.'
    });
  }

  var now = new Date().toISOString();
  var headers = personsData[0];
  var headersLower = headers.map(function(h) { return String(h).trim().toLowerCase(); });
  var colAdresseIdx = headersLower.indexOf('adresse');
  var colArbeitsplatzIdx = headersLower.indexOf('arbeitsplatzadresse');
  var existingRow = personsData[foundRowIndex - 1];
  var oldAdresse = String((colAdresseIdx !== -1 ? existingRow[colAdresseIdx] : '') || '').trim();
  var oldArbeitsplatz = String((colArbeitsplatzIdx !== -1 ? existingRow[colArbeitsplatzIdx] : '') || '').trim();
  var addressChanged = (oldAdresse.toLowerCase() !== adresse.toLowerCase()) ||
                       (oldArbeitsplatz.toLowerCase() !== arbeitsplatzAdresse.toLowerCase()) ||
                       data.addressChanged === true;

  // Immer dann ausführen, wenn sich die Adresse des Wohnorts oder Arbeitsplatzes ändert,
  // oder wenn noch kein Wert im Feld 'Entfernung zum Arbeitsplatz' vorhanden ist
  if (adresse && arbeitsplatzAdresse && (addressChanged || entfernungWohnortArbeitsplatz <= 0)) {
    var updatedDistanceKm = calculateDrivingDistanceKm(adresse, arbeitsplatzAdresse);
    if (updatedDistanceKm > 0) {
      entfernungWohnortArbeitsplatz = updatedDistanceKm;
    }
  } else if (!adresse || !arbeitsplatzAdresse) {
    if (addressChanged) {
      entfernungWohnortArbeitsplatz = 0;
    }
  }

  for (var c = 0; c < headers.length; c++) {
    var h = String(headers[c]).trim().toLowerCase();
    var col1Based = c + 1;
    if (h === 'name') personsSheet.getRange(foundRowIndex, col1Based).setValue(name);
    else if (h === 'vorname') personsSheet.getRange(foundRowIndex, col1Based).setValue(vorname);
    else if (h === 'geschlecht') personsSheet.getRange(foundRowIndex, col1Based).setValue(geschlecht);
    else if (h === 'email') personsSheet.getRange(foundRowIndex, col1Based).setValue(email);
    else if (h === 'telefonnummer') personsSheet.getRange(foundRowIndex, col1Based).setValue(telefonnummer);
    else if (h === 'adresse') personsSheet.getRange(foundRowIndex, col1Based).setValue(adresse);
    else if (h === 'arbeitsplatzadresse') personsSheet.getRange(foundRowIndex, col1Based).setValue(arbeitsplatzAdresse);
    else if (h === 'entfernungwohnortarbeitsplatz') personsSheet.getRange(foundRowIndex, col1Based).setValue(entfernungWohnortArbeitsplatz);
    else if (h === 'kfzmarke') personsSheet.getRange(foundRowIndex, col1Based).setValue(kfzMarke);
    else if (h === 'kfztyp') personsSheet.getRange(foundRowIndex, col1Based).setValue(kfzTyp);
    else if (h === 'kfzzusatz') personsSheet.getRange(foundRowIndex, col1Based).setValue(kfzZusatz);
    else if (h === 'kfzbaujahr') personsSheet.getRange(foundRowIndex, col1Based).setValue(kfzBaujahr);
    else if (h === 'fahrzeugtyp') personsSheet.getRange(foundRowIndex, col1Based).setValue(fahrzeugtyp);
    else if (h === 'kennzeichen') personsSheet.getRange(foundRowIndex, col1Based).setValue(kennzeichen);
    else if (h === 'anzahlmitfahrer') personsSheet.getRange(foundRowIndex, col1Based).setValue(anzahlMitfahrer);
    else if (h === 'kostenprokm') personsSheet.getRange(foundRowIndex, col1Based).setValue(kostenProKm);
    else if (h === 'istfahrer') personsSheet.getRange(foundRowIndex, col1Based).setValue(istFahrer);
    else if (h === 'istmitfahrer') personsSheet.getRange(foundRowIndex, col1Based).setValue(istMitfahrer);
    else if (h === 'updatedat') personsSheet.getRange(foundRowIndex, col1Based).setValue(now);
  }

  // Zeitlich abgegrenzte Adressen in 'PersonAdressen' aktualisieren
  var fullNameUpd = (vorname + ' ' + name).trim();
  var savedAdressenUpd;
  if (Array.isArray(data.adressen) && data.adressen.length > 0) {
    savedAdressenUpd = savePersonAdressenForPerson(ss, personId, fullNameUpd, data.adressen, now);
  } else {
    var existingPaList = getPersonAdressenMap(ss)[personId] || [];
    if (existingPaList.length === 0 && (adresse || arbeitsplatzAdresse)) {
      savedAdressenUpd = savePersonAdressenForPerson(ss, personId, fullNameUpd, [{
        id: 'padr_' + Utilities.getUuid(),
        personId: personId,
        adresse: adresse,
        arbeitsplatzAdresse: arbeitsplatzAdresse,
        entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
        datumVon: '',
        datumBis: ''
      }], now);
    } else if (addressChanged && existingPaList.length > 0) {
      existingPaList[existingPaList.length - 1].adresse = adresse;
      existingPaList[existingPaList.length - 1].arbeitsplatzAdresse = arbeitsplatzAdresse;
      existingPaList[existingPaList.length - 1].entfernungWohnortArbeitsplatz = entfernungWohnortArbeitsplatz;
      savedAdressenUpd = savePersonAdressenForPerson(ss, personId, fullNameUpd, existingPaList, now);
    } else {
      savedAdressenUpd = existingPaList;
    }
  }
  SpreadsheetApp.flush();

  // Falls sich Adressen geändert haben: selektiv betroffene Fahrstrecken & Monatsabrechnungen neu berechnen
  if (addressChanged || (Array.isArray(data.adressen) && data.adressen.length > 0)) {
    try {
      recalculateAffectedFahrgemeinschaftenForPersonServer(ss, personId);
    } catch (recalcErr) {
      Logger.log('Hinweis bei Neuberechnung nach Adressänderung: ' + recalcErr.toString());
    }
  }

  var updatedPerson = {
    id: personId,
    userId: targetRecord.userId,
    userEmail: targetRecord.userEmail,
    name: name,
    vorname: vorname,
    geschlecht: geschlecht,
    email: email,
    telefonnummer: telefonnummer,
    adresse: adresse,
    arbeitsplatzAdresse: arbeitsplatzAdresse,
    entfernungWohnortArbeitsplatz: entfernungWohnortArbeitsplatz,
    adressen: savedAdressenUpd,
    kfzMarke: kfzMarke,
    kfzTyp: kfzTyp,
    kfzZusatz: kfzZusatz,
    kfzBaujahr: kfzBaujahr,
    fahrzeugtyp: fahrzeugtyp,
    kennzeichen: kennzeichen,
    anzahlMitfahrer: anzahlMitfahrer,
    kostenProKm: kostenProKm,
    istFahrer: istFahrer,
    istMitfahrer: istMitfahrer,
    updatedAt: now
  };

  return jsonResponse({
    success: true,
    message: 'Personendatensatz erfolgreich aktualisiert.',
    person: updatedPerson
  });
}

/**
 * Ermittelt mit Hilfe von Google Maps (Maps.DirectionFinder.Mode.DRIVING + setOptimizeWaypoints)
 * die optimale Abhol-Reihenfolge der Mitfahrer vom Fahrer zum Ziel sowie pro Mitfahrer
 * die Anzahl der Kilometer und die Zeitdauer von der Adresse des Fahrers bzw. des vorherigen Mitfahrers.
 */
function calculateOptimalRouteWithGoogleMaps(fahrerObj, mitfahrerList, zielAdresse) {
  if (!fahrerObj || !mitfahrerList || mitfahrerList.length === 0) {
    return {
      mitfahrerIds: [],
      mitfahrerRouten: [],
      gesamtEntfernungKm: 0,
      gesamtZeitdauerMinuten: 0
    };
  }

  var fahrerAdresse = String(fahrerObj.adresse || '').trim();
  var destination = String(zielAdresse || fahrerObj.arbeitsplatzAdresse || '').trim();
  if (!destination) {
    for (var m = 0; m < mitfahrerList.length; m++) {
      var mArb = String(mitfahrerList[m].arbeitsplatzAdresse || '').trim();
      if (mArb) {
        destination = mArb;
        break;
      }
    }
  }
  if (!destination && mitfahrerList.length > 0) {
    destination = String(mitfahrerList[mitfahrerList.length - 1].adresse || '').trim();
  }

  // Versuch 1: Google Maps DirectionFinder mit Waypoint-Optimierung (setOptimizeWaypoints(true))
  if (fahrerAdresse && destination) {
    try {
      var finder = Maps.newDirectionFinder()
        .setOrigin(fahrerAdresse)
        .setDestination(destination)
        .setMode(Maps.DirectionFinder.Mode.DRIVING)
        .setOptimizeWaypoints(true);

      for (var i = 0; i < mitfahrerList.length; i++) {
        finder.addWaypoint(String(mitfahrerList[i].adresse || '').trim());
      }

      var directions = finder.getDirections();
      if (directions && directions.routes && directions.routes.length > 0) {
        var route = directions.routes[0];
        var waypointOrder = route.waypoint_order || [];
        var legs = route.legs || [];

        if (waypointOrder.length === mitfahrerList.length && legs.length >= mitfahrerList.length) {
          var orderedMitfahrer = [];
          for (var w = 0; w < waypointOrder.length; w++) {
            orderedMitfahrer.push(mitfahrerList[waypointOrder[w]]);
          }

          var routenInfos = [];
          var totalMeters = 0;
          var totalSeconds = 0;

          for (var k = 0; k < orderedMitfahrer.length; k++) {
            var curM = orderedMitfahrer[k];
            var isFirst = (k === 0);
            var prevP = isFirst ? fahrerObj : orderedMitfahrer[k - 1];
            var leg = legs[k];
            var distMeters = (leg && leg.distance && typeof leg.distance.value === 'number') ? leg.distance.value : 0;
            var durSeconds = (leg && leg.duration && typeof leg.duration.value === 'number') ? leg.duration.value : 0;

            totalMeters += distMeters;
            totalSeconds += durSeconds;

            var km = Math.round((distMeters / 1000) * 10) / 10;
            var min = durSeconds > 0 ? Math.max(1, Math.round(durSeconds / 60)) : 0;

            routenInfos.push({
              mitfahrerId: String(curM.id || ''),
              reihenfolge: k + 1,
              vonPersonId: String(prevP.id || ''),
              vonPersonName: String(prevP.name || ((prevP.vorname || '') + ' ' + (prevP.nachname || '')).trim() || ''),
              vonIstFahrer: isFirst,
              vonAdresse: String(prevP.adresse || ''),
              nachAdresse: String(curM.adresse || ''),
              entfernungKm: km,
              zeitdauerMinuten: min,
              zeitdauerSekunden: durSeconds
            });
          }

          // Letzte Teilstrecke vom letzten Mitfahrer zum Ziel zur Gesamtdauer/-strecke addieren
          var letzteEtappeKm = 0;
          var letzteEtappeMin = 0;
          var letzteEtappeSek = 0;
          if (legs.length > orderedMitfahrer.length) {
            var lastLeg = legs[orderedMitfahrer.length];
            if (lastLeg && lastLeg.distance && typeof lastLeg.distance.value === 'number') {
              totalMeters += lastLeg.distance.value;
              letzteEtappeKm = Math.round((lastLeg.distance.value / 1000) * 10) / 10;
            }
            if (lastLeg && lastLeg.duration && typeof lastLeg.duration.value === 'number') {
              totalSeconds += lastLeg.duration.value;
              letzteEtappeSek = lastLeg.duration.value;
              letzteEtappeMin = letzteEtappeSek > 0 ? Math.max(1, Math.round(letzteEtappeSek / 60)) : 0;
            }
          }

          return {
            mitfahrerIds: orderedMitfahrer.map(function(p) { return String(p.id || ''); }),
            mitfahrerRouten: routenInfos,
            letzteEtappeArbeitsplatzKm: letzteEtappeKm,
            letzteEtappeArbeitsplatzMinuten: letzteEtappeMin,
            letzteEtappeArbeitsplatzSekunden: letzteEtappeSek,
            gesamtEntfernungKm: Math.round((totalMeters / 1000) * 10) / 10,
            gesamtZeitdauerMinuten: totalSeconds > 0 ? Math.max(1, Math.round(totalSeconds / 60)) : 0
          };
        }
      }
    } catch (err) {
      Logger.log('Fehler bei Google Maps Waypoint-Optimierung: ' + err.toString());
    }
  }

  // Fallback: Paarweise Teilstrecken-Berechnung per Google Maps
  var fallbackRouten = [];
  var sumKm = 0;
  var sumMin = 0;
  for (var idx = 0; idx < mitfahrerList.length; idx++) {
    var mItem = mitfahrerList[idx];
    var first = (idx === 0);
    var prevItem = first ? fahrerObj : mitfahrerList[idx - 1];
    var legInfo = calculateDrivingLegKmAndDuration(prevItem.adresse, mItem.adresse);
    sumKm += legInfo.entfernungKm;
    sumMin += legInfo.zeitdauerMinuten;
    fallbackRouten.push({
      mitfahrerId: String(mItem.id || ''),
      reihenfolge: idx + 1,
      vonPersonId: String(prevItem.id || ''),
      vonPersonName: String(prevItem.name || ''),
      vonIstFahrer: first,
      vonAdresse: String(prevItem.adresse || ''),
      nachAdresse: String(mItem.adresse || ''),
      entfernungKm: legInfo.entfernungKm,
      zeitdauerMinuten: legInfo.zeitdauerMinuten,
      zeitdauerSekunden: legInfo.zeitdauerSekunden
    });
  }

  var fbLastLeg = { entfernungKm: 0, zeitdauerMinuten: 0, zeitdauerSekunden: 0 };
  if (mitfahrerList.length > 0 && destination) {
    fbLastLeg = calculateDrivingLegKmAndDuration(mitfahrerList[mitfahrerList.length - 1].adresse, destination);
    sumKm += fbLastLeg.entfernungKm;
    sumMin += fbLastLeg.zeitdauerMinuten;
  }

  return {
    mitfahrerIds: mitfahrerList.map(function(p) { return String(p.id || ''); }),
    mitfahrerRouten: fallbackRouten,
    letzteEtappeArbeitsplatzKm: fbLastLeg.entfernungKm,
    letzteEtappeArbeitsplatzMinuten: fbLastLeg.zeitdauerMinuten,
    letzteEtappeArbeitsplatzSekunden: fbLastLeg.zeitdauerSekunden,
    gesamtEntfernungKm: Math.round(sumKm * 10) / 10,
    gesamtZeitdauerMinuten: sumMin
  };
}

function calculateDrivingLegKmAndDuration(originAddr, destAddr) {
  var origin = String(originAddr || '').trim();
  var dest = String(destAddr || '').trim();
  if (!origin || !dest || origin.toLowerCase() === dest.toLowerCase()) {
    return { entfernungKm: 0, zeitdauerMinuten: 0, zeitdauerSekunden: 0 };
  }
  try {
    var directions = Maps.newDirectionFinder()
      .setOrigin(origin)
      .setDestination(dest)
      .setMode(Maps.DirectionFinder.Mode.DRIVING)
      .getDirections();
    if (directions && directions.routes && directions.routes.length > 0) {
      var legs = directions.routes[0].legs;
      if (legs && legs.length > 0) {
        var distMeters = (legs[0].distance && typeof legs[0].distance.value === 'number') ? legs[0].distance.value : 0;
        var durSeconds = (legs[0].duration && typeof legs[0].duration.value === 'number') ? legs[0].duration.value : 0;
        var km = Math.round((distMeters / 1000) * 10) / 10;
        var min = durSeconds > 0 ? Math.max(1, Math.round(durSeconds / 60)) : 0;
        return { entfernungKm: km, zeitdauerMinuten: min, zeitdauerSekunden: durSeconds };
      }
    }
  } catch (_) {}
  return { entfernungKm: 0, zeitdauerMinuten: 0, zeitdauerSekunden: 0 };
}

/**
 * ==============================================================================
 * Verwaltung der eigenen Tabellenblätter 'PersonAdressen', 'Teilnehmer',
 * 'Fahrstrecken' (Option B) und 'Monatsabrechnungen'
 * ==============================================================================
 */

/**
 * Liest alle Einträge aus dem Tabellenblatt 'PersonAdressen' (optional gefiltert nach personId).
 */
function getAllPersonAdressen(filterPersonId) {
  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var map = getPersonAdressenMap(ss);
  var cleanFilter = String(filterPersonId || '').trim();
  if (cleanFilter) {
    return map[cleanFilter] || [];
  }
  var all = [];
  for (var pId in map) {
    if (Object.prototype.hasOwnProperty.call(map, pId)) {
      all = all.concat(map[pId]);
    }
  }
  return all;
}

/**
 * Liest alle Einträge aus dem Tabellenblatt 'Teilnehmer' (optional gefiltert nach fahrgemeinschaftId).
 */
function getAllTeilnehmer(filterFahrgemeinschaftId) {
  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var map = getTeilnehmerByFahrgemeinschaftMap(ss);
  var cleanFilter = String(filterFahrgemeinschaftId || '').trim();
  if (cleanFilter) {
    return map[cleanFilter] ? map[cleanFilter].teilnehmer : [];
  }
  var all = [];
  for (var fgId in map) {
    if (Object.prototype.hasOwnProperty.call(map, fgId)) {
      all = all.concat(map[fgId].teilnehmer);
    }
  }
  return all;
}

/**
 * Liest das Tabellenblatt 'Teilnehmer' (inkl. zeitlicher Abgrenzung datumVon/datumBis,
 * Mehrfach-Zeiträumen pro Person und Fahrerwechsel) und gruppiert die Datensätze nach fahrgemeinschaftId.
 */
function getTeilnehmerByFahrgemeinschaftMap(ss) {
  var result = {};
  if (!ss) return result;
  var sheet = ss.getSheetByName(SHEET_TEILNEHMER);
  if (!sheet) return result;
  var data = sheet.getDataRange().getValues();
  if (data.length <= 1) return result;

  var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colId = headers.indexOf('id');
  var colFgId = headers.indexOf('fahrgemeinschaftid');
  var colPersonId = headers.indexOf('personid');
  var colPersonName = headers.indexOf('personname');
  var colRolle = headers.indexOf('rolle');
  var colDatumVon = headers.indexOf('datumvon');
  var colDatumBis = headers.indexOf('datumbis');
  var colReihenfolge = headers.indexOf('reihenfolge');
  var colVonPersonId = headers.indexOf('vonpersonid');
  var colVonPersonName = headers.indexOf('vonpersonname');
  var colVonIstFahrer = headers.indexOf('vonistfahrer');
  var colVonAdresse = headers.indexOf('vonadresse');
  var colNachAdresse = headers.indexOf('nachadresse');
  var colEntfernungKm = headers.indexOf('entfernungkm');
  var colZeitdauerMin = headers.indexOf('zeitdauerminuten');
  var colZeitdauerSek = headers.indexOf('zeitdauersekunden');
  var colUpdatedAt = headers.indexOf('updatedat');

  var rawByFg = {};

  for (var i = 1; i < data.length; i++) {
    var row = data[i];
    var fgId = String((colFgId !== -1 ? row[colFgId] : row[1]) || '').trim();
    var personId = String((colPersonId !== -1 ? row[colPersonId] : row[2]) || '').trim();
    if (!fgId || !personId) continue;

    var rolleRaw = String((colRolle !== -1 ? row[colRolle] : row[4]) || 'Mitfahrer').trim();
    var istFahrerRolle = rolleRaw.toLowerCase() === 'fahrer';
    var reihenfolgeVal = colReihenfolge !== -1 ? Number(row[colReihenfolge]) : (istFahrerRolle ? 0 : 1);
    if (isNaN(reihenfolgeVal)) {
      reihenfolgeVal = istFahrerRolle ? 0 : 1;
    }

    var rawVonIstFahrer = colVonIstFahrer !== -1 ? row[colVonIstFahrer] : (reihenfolgeVal <= 1);
    var vonIstFahrer = rawVonIstFahrer === true || String(rawVonIstFahrer).toLowerCase() === 'true';
    var entfernungKm = Number(String((colEntfernungKm !== -1 ? row[colEntfernungKm] : 0) || 0).replace(',', '.')) || 0;
    var zeitdauerMin = Number(colZeitdauerMin !== -1 ? row[colZeitdauerMin] : 0) || 0;
    var zeitdauerSek = Number(colZeitdauerSek !== -1 ? row[colZeitdauerSek] : 0) || (zeitdauerMin * 60);

    var entry = {
      id: String((colId !== -1 ? row[colId] : (fgId + '_' + personId + '_' + i)) || ''),
      fahrgemeinschaftId: fgId,
      personId: personId,
      personName: String((colPersonName !== -1 ? row[colPersonName] : '') || '').trim(),
      rolle: istFahrerRolle ? 'Fahrer' : 'Mitfahrer',
      datumVon: normalizeGermanDateCellServer(colDatumVon !== -1 ? row[colDatumVon] : ''),
      datumBis: normalizeGermanDateCellServer(colDatumBis !== -1 ? row[colDatumBis] : ''),
      reihenfolge: istFahrerRolle ? 0 : (reihenfolgeVal > 0 ? reihenfolgeVal : 1),
      vonPersonId: String((colVonPersonId !== -1 ? row[colVonPersonId] : '') || '').trim(),
      vonPersonName: String((colVonPersonName !== -1 ? row[colVonPersonName] : '') || '').trim(),
      vonIstFahrer: vonIstFahrer,
      vonAdresse: String((colVonAdresse !== -1 ? row[colVonAdresse] : '') || '').trim(),
      nachAdresse: String((colNachAdresse !== -1 ? row[colNachAdresse] : '') || '').trim(),
      entfernungKm: entfernungKm,
      zeitdauerMinuten: zeitdauerMin,
      zeitdauerSekunden: zeitdauerSek,
      updatedAt: String((colUpdatedAt !== -1 ? row[colUpdatedAt] : '') || '')
    };

    if (!rawByFg[fgId]) {
      rawByFg[fgId] = [];
    }
    rawByFg[fgId].push(entry);
  }

  for (var key in rawByFg) {
    if (!Object.prototype.hasOwnProperty.call(rawByFg, key)) continue;
    var items = rawByFg[key];
    items.sort(function(a, b) {
      var aIsDriver = a.rolle === 'Fahrer';
      var bIsDriver = b.rolle === 'Fahrer';
      if (aIsDriver && !bIsDriver) return -1;
      if (!aIsDriver && bIsDriver) return 1;
      var da = parseGermanOrIsoDateServer(a.datumVon);
      var db = parseGermanOrIsoDateServer(b.datumVon);
      if (da && db && da.getTime() !== db.getTime()) return da.getTime() - db.getTime();
      return a.reihenfolge - b.reihenfolge;
    });

    var fahrerId = '';
    var teilnehmerIds = [];
    var mitfahrerIds = [];
    var mitfahrerRouten = [];
    var mitfahrerPos = 0;

    for (var j = 0; j < items.length; j++) {
      var t = items[j];
      if (teilnehmerIds.indexOf(t.personId) === -1) {
        teilnehmerIds.push(t.personId);
      }
      if (t.rolle === 'Fahrer') {
        if (!fahrerId) fahrerId = t.personId;
      } else {
        if (mitfahrerIds.indexOf(t.personId) === -1) {
          mitfahrerPos++;
          mitfahrerIds.push(t.personId);
          if (t.entfernungKm > 0 || t.zeitdauerMinuten > 0 || t.zeitdauerSekunden > 0 || t.vonPersonId || t.vonAdresse || t.nachAdresse) {
            mitfahrerRouten.push({
              mitfahrerId: t.personId,
              reihenfolge: mitfahrerPos,
              vonPersonId: t.vonPersonId,
              vonPersonName: t.vonPersonName,
              vonIstFahrer: t.vonIstFahrer,
              vonAdresse: t.vonAdresse,
              nachAdresse: t.nachAdresse,
              entfernungKm: t.entfernungKm,
              zeitdauerMinuten: t.zeitdauerMinuten,
              zeitdauerSekunden: t.zeitdauerSekunden
            });
          }
        }
      }
    }

    result[key] = {
      teilnehmer: items,
      fahrerId: fahrerId,
      teilnehmerIds: teilnehmerIds,
      mitfahrerIds: mitfahrerIds,
      mitfahrerRouten: mitfahrerRouten
    };
  }

  return result;
}

/**
 * Speichert alle zeitlich abgegrenzten Teilnehmer-Einträge (Fahrer & Mitfahrer inkl. datumVon/datumBis)
 * einer Fahrgemeinschaft im eigenen Tabellenblatt 'Teilnehmer'.
 * Unterstützt mehrfache Zeiträume pro Person sowie Fahrerwechsel.
 * (Abwärtskompatibel: falls keine expliziten Einträge mit datumVon/datumBis übergeben werden,
 * werden sie aus fahrerId + teilnehmerIds mit FG-Zeitraum erzeugt.)
 */
function saveTeilnehmerForFahrgemeinschaft(ss, fgId, fahrerId, teilnehmerIds, mitfahrerRouten, personMap, timestamp, explicitTeilnehmerEntries, fgDatumVon, fgDatumBis) {
  if (!ss || !fgId) return [];
  var sheet = ss.getSheetByName(SHEET_TEILNEHMER);
  if (!sheet) return [];

  var pMap = personMap || readPersonMapRaw(ss);
  var now = timestamp || new Date().toISOString();
  var cleanFahrerId = String(fahrerId || '').trim();
  var defaultVon = normalizeGermanDateCellServer(fgDatumVon || '');
  var defaultBis = normalizeGermanDateCellServer(fgDatumBis || '');

  // Bestehende Zeilen dieser Fahrgemeinschaft im Blatt 'Teilnehmer' von unten nach oben löschen
  var data = sheet.getDataRange().getValues();
  var headers = data.length > 0 ? data[0].map(function(h) { return String(h).trim().toLowerCase(); }) : [];
  if (data.length > 1) {
    var colFgId = headers.indexOf('fahrgemeinschaftid');
    if (colFgId === -1) colFgId = 1;
    for (var i = data.length - 1; i >= 1; i--) {
      if (String(data[i][colFgId] || '').trim() === fgId) {
        sheet.deleteRow(i + 1);
      }
    }
  }

  var entriesToSave = [];
  if (Array.isArray(explicitTeilnehmerEntries) && explicitTeilnehmerEntries.length > 0) {
    var seenIds = {};
    for (var e = 0; e < explicitTeilnehmerEntries.length; e++) {
      var rawE = explicitTeilnehmerEntries[e];
      if (!rawE) continue;
      var pid = String(rawE.personId || rawE.personid || '').trim();
      if (!pid) continue;
      var pObj = pMap[pid] || {};
      var rolleStr = String(rawE.rolle || 'Mitfahrer').trim().toLowerCase() === 'fahrer' ? 'Fahrer' : 'Mitfahrer';
      var eVon = normalizeGermanDateCellServer(rawE.datumVon || rawE.datumvon || defaultVon);
      var eBis = normalizeGermanDateCellServer(rawE.datumBis || rawE.datumbis || defaultBis);
      var eId = String(rawE.id || '').trim();
      if (!eId || seenIds[eId]) {
        eId = fgId + '_' + pid + '_' + (e + 1);
      }
      seenIds[eId] = true;
      entriesToSave.push({
        id: eId,
        fahrgemeinschaftId: fgId,
        personId: pid,
        personName: String(rawE.personName || pObj.name || ''),
        rolle: rolleStr,
        datumVon: eVon,
        datumBis: eBis,
        updatedAt: now
      });
    }
  } else {
    // Legacy-Fallback aus fahrerId + teilnehmerIds
    if (cleanFahrerId) {
      var fPerson = pMap[cleanFahrerId] || {};
      entriesToSave.push({
        id: fgId + '_' + cleanFahrerId,
        fahrgemeinschaftId: fgId,
        personId: cleanFahrerId,
        personName: String(fPerson.name || ''),
        rolle: 'Fahrer',
        datumVon: defaultVon,
        datumBis: defaultBis,
        updatedAt: now
      });
    }
    var inputIds = Array.isArray(teilnehmerIds) ? teilnehmerIds : [];
    var seenM = {};
    for (var ti = 0; ti < inputIds.length; ti++) {
      var tid = String(inputIds[ti] || '').trim();
      if (tid && tid !== cleanFahrerId && !seenM[tid]) {
        seenM[tid] = true;
        var mPerson = pMap[tid] || {};
        entriesToSave.push({
          id: fgId + '_' + tid,
          fahrgemeinschaftId: fgId,
          personId: tid,
          personName: String(mPerson.name || ''),
          rolle: 'Mitfahrer',
          datumVon: defaultVon,
          datumBis: defaultBis,
          updatedAt: now
        });
      }
    }
  }

  for (var s = 0; s < entriesToSave.length; s++) {
    var item = entriesToSave[s];
    var rowVals = new Array(headers.length > 0 ? headers.length : 8);
    if (headers.length > 0) {
      for (var hc = 0; hc < headers.length; hc++) {
        var h = headers[hc];
        if (h === 'id') rowVals[hc] = item.id;
        else if (h === 'fahrgemeinschaftid') rowVals[hc] = item.fahrgemeinschaftId;
        else if (h === 'personid') rowVals[hc] = item.personId;
        else if (h === 'personname') rowVals[hc] = item.personName;
        else if (h === 'rolle') rowVals[hc] = item.rolle;
        else if (h === 'datumvon') rowVals[hc] = item.datumVon;
        else if (h === 'datumbis') rowVals[hc] = item.datumBis;
        else if (h === 'updatedat') rowVals[hc] = item.updatedAt;
        else rowVals[hc] = '';
      }
    } else {
      rowVals = [item.id, item.fahrgemeinschaftId, item.personId, item.personName, item.rolle, item.datumVon, item.datumBis, item.updatedAt];
    }
    var nextRow = sheet.getLastRow() + 1;
    var idxVon = headers.indexOf('datumvon');
    var idxBis = headers.indexOf('datumbis');
    if (idxVon !== -1) sheet.getRange(nextRow, idxVon + 1).setNumberFormat('@');
    if (idxBis !== -1) sheet.getRange(nextRow, idxBis + 1).setNumberFormat('@');
    sheet.getRange(nextRow, 1, 1, rowVals.length).setValues([rowVals]);
  }

  return entriesToSave;
}

/**
 * Liest alle Fahrstrecken aus dem Tabellenblatt 'Fahrstrecken' (Option B)
 * (optional gefiltert nach fahrgemeinschaftId).
 */
function getAllFahrstrecken(filterFahrgemeinschaftId) {
  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var map = getFahrstreckenByFahrgemeinschaftMap(ss);
  var cleanFilter = String(filterFahrgemeinschaftId || '').trim();
  if (cleanFilter) {
    return map[cleanFilter] || [];
  }
  var all = [];
  for (var fgId in map) {
    if (Object.prototype.hasOwnProperty.call(map, fgId)) {
      all = all.concat(map[fgId]);
    }
  }
  return all;
}

/**
 * Liest das Tabellenblatt 'Fahrstrecken' (Option B: 1 Zeile pro Etappe) und gruppiert
 * die Etappen je fahrstreckeId zu zeitlich abgegrenzten Fahrstrecken-Objekten pro fahrgemeinschaftId.
 */
function getFahrstreckenByFahrgemeinschaftMap(ss) {
  var result = {};
  if (!ss) return result;
  var sheet = ss.getSheetByName(SHEET_FAHRSTRECKEN);
  if (!sheet) return result;
  var data = sheet.getDataRange().getValues();
  if (data.length <= 1) return result;

  var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colFsId = headers.indexOf('fahrstreckeid');
  var colFgId = headers.indexOf('fahrgemeinschaftid');
  var colVon = headers.indexOf('datumvon');
  var colBis = headers.indexOf('datumbis');
  var colGrund = headers.indexOf('grund');
  var colFahrerId = headers.indexOf('fahrerid');
  var colFahrerName = headers.indexOf('fahrername');
  var colReihenfolge = headers.indexOf('reihenfolge');
  var colPersonId = headers.indexOf('personid');
  var colVonPersonId = headers.indexOf('vonpersonid');
  var colVonPersonName = headers.indexOf('vonpersonname');
  var colVonIstFahrer = headers.indexOf('vonistfahrer');
  var colVonAdresse = headers.indexOf('vonadresse');
  var colNachAdresse = headers.indexOf('nachadresse');
  var colNachIstArb = headers.indexOf('nachistarbeitsplatz');
  var colEntfernungKm = headers.indexOf('entfernungkm');
  var colZeitMin = headers.indexOf('zeitdauerminuten');
  var colZeitSek = headers.indexOf('zeitdauersekunden');
  var colGesamtKm = headers.indexOf('gesamtentfernungkm');
  var colGesamtMin = headers.indexOf('gesamtzeitdauerminuten');
  var colSignatur = headers.indexOf('signatur');
  var colBerechnetAm = headers.indexOf('berechnetam');
  var colUpdatedAt = headers.indexOf('updatedat');

  var grouped = {};
  for (var i = 1; i < data.length; i++) {
    var row = data[i];
    var fsId = String((colFsId !== -1 ? row[colFsId] : row[1]) || '').trim();
    var fgId = String((colFgId !== -1 ? row[colFgId] : row[2]) || '').trim();
    if (!fsId || !fgId) continue;

    if (!grouped[fsId]) {
      grouped[fsId] = {
        id: fsId,
        fahrgemeinschaftId: fgId,
        datumVon: normalizeGermanDateCellServer(colVon !== -1 ? row[colVon] : ''),
        datumBis: normalizeGermanDateCellServer(colBis !== -1 ? row[colBis] : ''),
        grund: String((colGrund !== -1 ? row[colGrund] : '') || '').trim(),
        fahrerId: String((colFahrerId !== -1 ? row[colFahrerId] : '') || '').trim(),
        fahrerName: String((colFahrerName !== -1 ? row[colFahrerName] : '') || '').trim(),
        fahrerAdresse: '',
        zielAdresse: '',
        mitfahrerRouten: [],
        letzteEtappeArbeitsplatzKm: 0,
        letzteEtappeArbeitsplatzMinuten: 0,
        letzteEtappeArbeitsplatzSekunden: 0,
        gesamtEntfernungKm: Number(String((colGesamtKm !== -1 ? row[colGesamtKm] : 0) || 0).replace(',', '.')) || 0,
        gesamtZeitdauerMinuten: Number(colGesamtMin !== -1 ? row[colGesamtMin] : 0) || 0,
        signatur: String((colSignatur !== -1 ? row[colSignatur] : '') || '').trim(),
        berechnetAm: String((colBerechnetAm !== -1 ? row[colBerechnetAm] : '') || ''),
        updatedAt: String((colUpdatedAt !== -1 ? row[colUpdatedAt] : '') || ''),
        _rows: []
      };
    }

    var rawIsArb = colNachIstArb !== -1 ? row[colNachIstArb] : false;
    var isArb = rawIsArb === true || String(rawIsArb).toLowerCase() === 'true';
    var rawVonIsDriver = colVonIstFahrer !== -1 ? row[colVonIstFahrer] : false;
    var vonIsDriver = rawVonIsDriver === true || String(rawVonIsDriver).toLowerCase() === 'true';
    var pos = Number(colReihenfolge !== -1 ? row[colReihenfolge] : 0) || 0;
    var distKm = Number(String((colEntfernungKm !== -1 ? row[colEntfernungKm] : 0) || 0).replace(',', '.')) || 0;
    var durMin = Number(colZeitMin !== -1 ? row[colZeitMin] : 0) || 0;
    var durSek = Number(colZeitSek !== -1 ? row[colZeitSek] : 0) || (durMin * 60);
    var vAdr = String((colVonAdresse !== -1 ? row[colVonAdresse] : '') || '').trim();
    var nAdr = String((colNachAdresse !== -1 ? row[colNachAdresse] : '') || '').trim();

    if (pos === 0) {
      grouped[fsId].fahrerAdresse = vAdr;
      grouped[fsId].zielAdresse = nAdr;
    } else if (isArb) {
      grouped[fsId].letzteEtappeArbeitsplatzKm = distKm;
      grouped[fsId].letzteEtappeArbeitsplatzMinuten = durMin;
      grouped[fsId].letzteEtappeArbeitsplatzSekunden = durSek;
      if (nAdr) grouped[fsId].zielAdresse = nAdr;
    } else {
      var mId = String((colPersonId !== -1 ? row[colPersonId] : '') || '').trim();
      if (mId) {
        if (vonIsDriver && vAdr) grouped[fsId].fahrerAdresse = vAdr;
        grouped[fsId].mitfahrerRouten.push({
          mitfahrerId: mId,
          reihenfolge: pos,
          vonPersonId: String((colVonPersonId !== -1 ? row[colVonPersonId] : '') || '').trim(),
          vonPersonName: String((colVonPersonName !== -1 ? row[colVonPersonName] : '') || '').trim(),
          vonIstFahrer: vonIsDriver,
          vonAdresse: vAdr,
          nachAdresse: nAdr,
          entfernungKm: distKm,
          zeitdauerMinuten: durMin,
          zeitdauerSekunden: durSek
        });
      }
    }
  }

  for (var fsKey in grouped) {
    if (!Object.prototype.hasOwnProperty.call(grouped, fsKey)) continue;
    var fs = grouped[fsKey];
    fs.mitfahrerRouten.sort(function(a, b) { return a.reihenfolge - b.reihenfolge; });
    delete fs._rows;
    if (!result[fs.fahrgemeinschaftId]) result[fs.fahrgemeinschaftId] = [];
    result[fs.fahrgemeinschaftId].push(fs);
  }

  for (var fgKey in result) {
    if (Object.prototype.hasOwnProperty.call(result, fgKey)) {
      result[fgKey].sort(function(a, b) {
        var da = parseGermanOrIsoDateServer(a.datumVon);
        var db = parseGermanOrIsoDateServer(b.datumVon);
        if (!da && !db) return 0;
        if (!da) return -1;
        if (!db) return 1;
        return da.getTime() - db.getTime();
      });
    }
  }
  return result;
}

/**
 * Speichert alle zeitlich abgegrenzten Fahrstrecken einer Fahrgemeinschaft
 * im Option-B-Format (1 Zeile pro Etappe) im Tabellenblatt 'Fahrstrecken'.
 */
function saveFahrstreckenForFahrgemeinschaft(ss, fgId, fahrstrecken, personMap, timestamp) {
  if (!ss || !fgId || !Array.isArray(fahrstrecken)) return;
  var sheet = ss.getSheetByName(SHEET_FAHRSTRECKEN);
  if (!sheet) return;

  var pMap = personMap || readPersonMapRaw(ss);
  var now = timestamp || new Date().toISOString();

  // Bestehende Zeilen dieser Fahrgemeinschaft entfernen (von unten nach oben)
  var data = sheet.getDataRange().getValues();
  if (data.length > 1) {
    var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
    var colFgId = headers.indexOf('fahrgemeinschaftid');
    if (colFgId === -1) colFgId = 2;
    for (var i = data.length - 1; i >= 1; i--) {
      if (String(data[i][colFgId] || '').trim() === fgId) {
        sheet.deleteRow(i + 1);
      }
    }
  }

  for (var f = 0; f < fahrstrecken.length; f++) {
    var fs = fahrstrecken[f];
    if (!fs) continue;
    var fsId = String(fs.id || fs.fahrstreckeId || (fgId + '_fs_' + (f + 1))).trim();
    var vonStr = normalizeGermanDateCellServer(fs.datumVon || '');
    var bisStr = normalizeGermanDateCellServer(fs.datumBis || '');
    var grundStr = String(fs.grund || '').trim();
    var fId = String(fs.fahrerId || '').trim();
    var fName = String(fs.fahrerName || (pMap[fId] ? pMap[fId].name : '') || '').trim();
    var gesamtKm = Number(fs.gesamtEntfernungKm) || 0;
    var gesamtMin = Number(fs.gesamtZeitdauerMinuten) || 0;
    var sig = String(fs.signatur || '').trim();
    var berAm = String(fs.berechnetAm || now);
    var routen = Array.isArray(fs.mitfahrerRouten) ? fs.mitfahrerRouten.slice() : [];
    routen.sort(function(a, b) { return (Number(a.reihenfolge) || 1) - (Number(b.reihenfolge) || 1); });

    var rowsToWrite = [];
    if (routen.length === 0) {
      rowsToWrite.push([
        fsId + '_0', fsId, fgId, vonStr, bisStr, grundStr, fId, fName,
        0, fId, fName, fId, fName, true,
        String(fs.fahrerAdresse || ''), String(fs.zielAdresse || ''), true,
        gesamtKm, gesamtMin, gesamtMin * 60,
        gesamtKm, gesamtMin, sig, berAm, now
      ]);
    } else {
      for (var r = 0; r < routen.length; r++) {
        var leg = routen[r];
        var mId = String(leg.mitfahrerId || leg.personId || '').trim();
        var mName = String((pMap[mId] ? pMap[mId].name : '') || '');
        var vId = String(leg.vonPersonId || '');
        var vName = String(leg.vonPersonName || (pMap[vId] ? pMap[vId].name : '') || '');
        rowsToWrite.push([
          fsId + '_' + (r + 1), fsId, fgId, vonStr, bisStr, grundStr, fId, fName,
          r + 1, mId, mName, vId, vName, leg.vonIstFahrer === true,
          String(leg.vonAdresse || ''), String(leg.nachAdresse || ''), false,
          Number(leg.entfernungKm) || 0, Number(leg.zeitdauerMinuten) || 0, Number(leg.zeitdauerSekunden) || 0,
          gesamtKm, gesamtMin, sig, berAm, now
        ]);
      }
      var lastLeg = routen[routen.length - 1];
      var lastMId = String(lastLeg.mitfahrerId || lastLeg.personId || '');
      var lastMName = String((pMap[lastMId] ? pMap[lastMId].name : '') || '');
      rowsToWrite.push([
        fsId + '_' + (routen.length + 1), fsId, fgId, vonStr, bisStr, grundStr, fId, fName,
        routen.length + 1, '', 'Arbeitsplatz', lastMId, lastMName, false,
        String(lastLeg.nachAdresse || ''), String(fs.zielAdresse || ''), true,
        Number(fs.letzteEtappeArbeitsplatzKm) || 0,
        Number(fs.letzteEtappeArbeitsplatzMinuten) || 0,
        Number(fs.letzteEtappeArbeitsplatzSekunden) || 0,
        gesamtKm, gesamtMin, sig, berAm, now
      ]);
    }

    for (var rw = 0; rw < rowsToWrite.length; rw++) {
      var nextRow = sheet.getLastRow() + 1;
      sheet.getRange(nextRow, 4, 1, 2).setNumberFormat('@');
      sheet.getRange(nextRow, 1, 1, rowsToWrite[rw].length).setValues([rowsToWrite[rw]]);
    }
  }
}

/**
 * Erzeugt serverseitig vollautomatisch alle zeitlich abgegrenzten Fahrstrecken-Zeiträume
 * inkl. Grund (Beginn/Ende Mitgliedschaft, Fahrerwechsel, Adresswechsel) und gleicht sie
 * selektiv über ihre Signatur gegen bestehende Fahrstrecken ab, sodass nur betroffene Zeiträume
 * neu per Google Maps berechnet werden müssen.
 */
function generateFahrstreckenPlanServer(fgId, datumVon, datumBis, teilnehmerEntries, existingFahrstrecken, personMap) {
  var fgStart = parseGermanOrIsoDateServer(datumVon);
  var fgEnd = parseGermanOrIsoDateServer(datumBis);
  if (!fgStart || !fgEnd || fgStart.getTime() > fgEnd.getTime()) {
    return { eintraege: [], hasChanges: false };
  }

  function addDays(d, days) {
    return new Date(d.getFullYear(), d.getMonth(), d.getDate() + days);
  }
  function nameFor(pid) {
    if (personMap[pid] && personMap[pid].name) return personMap[pid].name;
    for (var ti = 0; ti < teilnehmerEntries.length; ti++) {
      if (teilnehmerEntries[ti].personId === pid && teilnehmerEntries[ti].personName) {
        return teilnehmerEntries[ti].personName;
      }
    }
    return pid;
  }
  function isActiveOn(entry, dt) {
    var rawVon = parseGermanOrIsoDateServer(entry.datumVon) || fgStart;
    var rawBis = parseGermanOrIsoDateServer(entry.datumBis) || fgEnd;
    var effVon = rawVon.getTime() < fgStart.getTime() ? fgStart : rawVon;
    var effBis = rawBis.getTime() > fgEnd.getTime() ? fgEnd : rawBis;
    return dt.getTime() >= effVon.getTime() && dt.getTime() <= effBis.getTime();
  }

  var boundaryTimes = {};
  boundaryTimes[fgStart.getTime()] = fgStart;
  var involvedIds = {};

  for (var t = 0; t < teilnehmerEntries.length; t++) {
    var te = teilnehmerEntries[t];
    if (!te || !te.personId) continue;
    involvedIds[te.personId] = true;
    var rawVon = parseGermanOrIsoDateServer(te.datumVon) || fgStart;
    var rawBis = parseGermanOrIsoDateServer(te.datumBis) || fgEnd;
    var effVon = rawVon.getTime() < fgStart.getTime() ? fgStart : rawVon;
    var effBis = rawBis.getTime() > fgEnd.getTime() ? fgEnd : rawBis;
    if (effVon.getTime() > effBis.getTime()) continue;
    if (effVon.getTime() > fgStart.getTime()) boundaryTimes[effVon.getTime()] = effVon;
    var dayAfter = addDays(effBis, 1);
    if (dayAfter.getTime() <= fgEnd.getTime()) boundaryTimes[dayAfter.getTime()] = dayAfter;
  }

  for (var pid in involvedIds) {
    if (!Object.prototype.hasOwnProperty.call(involvedIds, pid)) continue;
    var pObj = personMap[pid];
    if (!pObj || !Array.isArray(pObj.adressen)) continue;
    for (var a = 0; a < pObj.adressen.length; a++) {
      var aVon = parseGermanOrIsoDateServer(pObj.adressen[a].datumVon);
      var aBis = parseGermanOrIsoDateServer(pObj.adressen[a].datumBis);
      if (aVon && aVon.getTime() > fgStart.getTime() && aVon.getTime() <= fgEnd.getTime()) {
        boundaryTimes[aVon.getTime()] = aVon;
      }
      if (aBis) {
        var aAfter = addDays(aBis, 1);
        if (aAfter.getTime() > fgStart.getTime() && aAfter.getTime() <= fgEnd.getTime()) {
          boundaryTimes[aAfter.getTime()] = aAfter;
        }
      }
    }
  }

  var boundaries = Object.keys(boundaryTimes).map(function(k) { return boundaryTimes[k]; });
  boundaries.sort(function(a, b) { return a.getTime() - b.getTime(); });

  var rawSlices = [];
  for (var b = 0; b < boundaries.length; b++) {
    var sStart = boundaries[b];
    var sEnd = (b + 1 < boundaries.length) ? addDays(boundaries[b + 1], -1) : fgEnd;
    if (sStart.getTime() > sEnd.getTime()) continue;

    var activeFahrerId = '';
    for (var f = 0; f < teilnehmerEntries.length; f++) {
      if (String(teilnehmerEntries[f].rolle || '').toLowerCase() === 'fahrer' && isActiveOn(teilnehmerEntries[f], sStart)) {
        activeFahrerId = teilnehmerEntries[f].personId;
        break;
      }
    }

    var activeMitfahrer = [];
    for (var m = 0; m < teilnehmerEntries.length; m++) {
      var tm = teilnehmerEntries[m];
      if (String(tm.rolle || '').toLowerCase() !== 'fahrer' &&
          tm.personId !== activeFahrerId &&
          isActiveOn(tm, sStart) &&
          activeMitfahrer.indexOf(tm.personId) === -1) {
        activeMitfahrer.push(tm.personId);
      }
    }

    var fAdrObj = getPersonAdresseForDateServer(personMap[activeFahrerId], sStart);
    var fahrerAdresse = String(fAdrObj.adresse || '').trim();
    var zielAdresse = String(fAdrObj.arbeitsplatzAdresse || '').trim();
    var addrSnap = {};
    if (activeFahrerId) {
      addrSnap[activeFahrerId] = fahrerAdresse.toLowerCase() + '|' + zielAdresse.toLowerCase();
    }

    var sortedM = activeMitfahrer.slice().sort();
    var sigParts = [];
    for (var sm = 0; sm < sortedM.length; sm++) {
      var mid = sortedM[sm];
      var mAdrObj = getPersonAdresseForDateServer(personMap[mid], sStart);
      var mAdr = String(mAdrObj.adresse || '').trim();
      var mWork = String(mAdrObj.arbeitsplatzAdresse || '').trim();
      var mDist = (Number(mAdrObj.entfernungWohnortArbeitsplatz) || 0).toFixed(1);
      if (!zielAdresse && mWork) zielAdresse = mWork;
      addrSnap[mid] = mAdr.toLowerCase() + '|' + mWork.toLowerCase();
      sigParts.push(mid + ':' + mAdr.toLowerCase() + ':' + mWork.toLowerCase() + ':' + mDist);
    }

    var signatur = activeFahrerId + '|' + fahrerAdresse.toLowerCase() + '|' + zielAdresse.toLowerCase() + '|' + sigParts.join(',');
    if (rawSlices.length > 0 && rawSlices[rawSlices.length - 1].signatur === signatur) {
      rawSlices[rawSlices.length - 1].bis = sEnd;
    } else {
      rawSlices.push({
        von: sStart,
        bis: sEnd,
        fahrerId: activeFahrerId,
        fahrerName: activeFahrerId ? nameFor(activeFahrerId) : '',
        fahrerAdresse: fahrerAdresse,
        zielAdresse: zielAdresse,
        mitfahrerIds: activeMitfahrer,
        addrSnap: addrSnap,
        signatur: signatur
      });
    }
  }

  var existingList = Array.isArray(existingFahrstrecken) ? existingFahrstrecken : [];
  var usedExistingIds = {};
  var planEntries = [];

  for (var i = 0; i < rawSlices.length; i++) {
    var cur = rawSlices[i];
    var grund = 'Beginn Fahrgemeinschaft';
    if (i > 0) {
      var prev = rawSlices[i - 1];
      var reasons = [];
      if (prev.fahrerId !== cur.fahrerId) {
        if (prev.fahrerId && cur.fahrerId) reasons.push('Fahrerwechsel: ' + prev.fahrerName + ' → ' + cur.fahrerName);
        else if (cur.fahrerId) reasons.push('Beginn Fahrer: ' + cur.fahrerName);
        else if (prev.fahrerId) reasons.push('Ende Fahrer: ' + prev.fahrerName);
      }
      var joined = cur.mitfahrerIds.filter(function(id) { return prev.mitfahrerIds.indexOf(id) === -1 && id !== prev.fahrerId; });
      var left = prev.mitfahrerIds.filter(function(id) { return cur.mitfahrerIds.indexOf(id) === -1 && id !== cur.fahrerId; });
      if (joined.length > 0) reasons.push('Beginn Mitgliedschaft: ' + joined.map(nameFor).join(', '));
      if (left.length > 0) reasons.push('Ende Mitgliedschaft: ' + left.map(nameFor).join(', '));

      var addrChangedNames = [];
      for (var ak in cur.addrSnap) {
        if (Object.prototype.hasOwnProperty.call(cur.addrSnap, ak) && prev.addrSnap[ak] && prev.addrSnap[ak] !== cur.addrSnap[ak]) {
          var an = nameFor(ak);
          if (addrChangedNames.indexOf(an) === -1) addrChangedNames.push(an);
        }
      }
      if (addrChangedNames.length > 0) reasons.push('Adresswechsel: ' + addrChangedNames.join(', '));
      grund = reasons.length > 0 ? reasons.join('; ') : 'Änderung Zeitraum';
    }

    var vonStr = formatDeDateServer(cur.von);
    var bisStr = formatDeDateServer(cur.bis);
    var exactMatch = null;
    var sigMatch = null;

    for (var ex = 0; ex < existingList.length; ex++) {
      var cand = existingList[ex];
      if (!cand || !cand.signatur || cand.signatur !== cur.signatur) continue;
      var ready = !cur.fahrerId || cur.mitfahrerIds.length === 0 ||
                  (Array.isArray(cand.mitfahrerRouten) && cand.mitfahrerRouten.length === cur.mitfahrerIds.length && !!cand.berechnetAm);
      if (!ready) continue;
      if (!usedExistingIds[cand.id] && cand.datumVon === vonStr && cand.datumBis === bisStr) {
        exactMatch = cand;
        break;
      }
      if (!sigMatch) sigMatch = cand;
    }

    if (exactMatch) {
      usedExistingIds[exactMatch.id] = true;
      var sameReason = exactMatch.grund === grund;
      var reused = JSON.parse(JSON.stringify(exactMatch));
      reused.grund = grund;
      planEntries.push({
        strecke: reused,
        activeMitfahrerIds: cur.mitfahrerIds,
        needsRouteCalculation: false,
        isUnchanged: sameReason
      });
    } else if (sigMatch) {
      var reuseId = !usedExistingIds[sigMatch.id] ? sigMatch.id : (fgId + '_fs_' + (i + 1) + '_' + Utilities.getUuid().substring(0, 6));
      usedExistingIds[reuseId] = true;
      var adj = JSON.parse(JSON.stringify(sigMatch));
      adj.id = reuseId;
      adj.fahrgemeinschaftId = fgId;
      adj.datumVon = vonStr;
      adj.datumBis = bisStr;
      adj.grund = grund;
      adj.fahrerName = cur.fahrerName;
      adj.fahrerAdresse = cur.fahrerAdresse;
      adj.zielAdresse = cur.zielAdresse;
      adj.signatur = cur.signatur;
      planEntries.push({
        strecke: adj,
        activeMitfahrerIds: cur.mitfahrerIds,
        needsRouteCalculation: false,
        isUnchanged: false
      });
    } else {
      var needsCalc = !!cur.fahrerId && cur.mitfahrerIds.length > 0;
      planEntries.push({
        strecke: {
          id: fgId + '_fs_' + (i + 1) + '_' + Utilities.getUuid().substring(0, 6),
          fahrgemeinschaftId: fgId,
          datumVon: vonStr,
          datumBis: bisStr,
          grund: grund,
          fahrerId: cur.fahrerId,
          fahrerName: cur.fahrerName,
          fahrerAdresse: cur.fahrerAdresse,
          zielAdresse: cur.zielAdresse,
          mitfahrerRouten: [],
          letzteEtappeArbeitsplatzKm: 0,
          letzteEtappeArbeitsplatzMinuten: 0,
          letzteEtappeArbeitsplatzSekunden: 0,
          gesamtEntfernungKm: 0,
          gesamtZeitdauerMinuten: 0,
          signatur: cur.signatur,
          berechnetAm: needsCalc ? '' : new Date().toISOString(),
          updatedAt: new Date().toISOString()
        },
        activeMitfahrerIds: cur.mitfahrerIds,
        needsRouteCalculation: needsCalc,
        isUnchanged: false
      });
    }
  }

  var hasChanges = planEntries.length !== existingList.length || planEntries.some(function(e) { return !e.isUnchanged; });
  return { eintraege: planEntries, hasChanges: hasChanges };
}

/**
 * Synchronisiert die zeitlichen Fahrstrecken einer Fahrgemeinschaft:
 * Berechnet NUR betroffene/fehlende Fahrstreckenzeiträume per Google Maps neu
 * (oder alle bei forceRecalculate === true).
 */
function syncFahrstreckenForFahrgemeinschaftServer(ss, fgId, datumVon, datumBis, teilnehmerEntries, existingFahrstrecken, personMap, forceRecalculate) {
  var plan = generateFahrstreckenPlanServer(fgId, datumVon, datumBis, teilnehmerEntries, existingFahrstrecken, personMap);
  var resultStrecken = [];
  var anyChanged = plan.hasChanges;
  var now = new Date().toISOString();

  for (var i = 0; i < plan.eintraege.length; i++) {
    var entry = plan.eintraege[i];
    var fs = entry.strecke;
    if (forceRecalculate === true || entry.needsRouteCalculation) {
      var sliceStart = parseGermanOrIsoDateServer(fs.datumVon) || new Date();
      var fBase = personMap[fs.fahrerId];
      if (fBase && entry.activeMitfahrerIds.length > 0) {
        var fAdr = getPersonAdresseForDateServer(fBase, sliceStart);
        var fahrerForMaps = {
          id: fBase.id,
          name: fBase.name,
          adresse: fAdr.adresse || fs.fahrerAdresse,
          arbeitsplatzAdresse: fAdr.arbeitsplatzAdresse || fs.zielAdresse
        };
        var mitfahrerForMaps = [];
        for (var m = 0; m < entry.activeMitfahrerIds.length; m++) {
          var mBase = personMap[entry.activeMitfahrerIds[m]];
          if (!mBase) continue;
          var mAdr = getPersonAdresseForDateServer(mBase, sliceStart);
          mitfahrerForMaps.push({
            id: mBase.id,
            name: mBase.name,
            adresse: mAdr.adresse || mBase.adresse,
            arbeitsplatzAdresse: mAdr.arbeitsplatzAdresse || mBase.arbeitsplatzAdresse
          });
        }
        var opt = calculateOptimalRouteWithGoogleMaps(fahrerForMaps, mitfahrerForMaps, fs.zielAdresse || fahrerForMaps.arbeitsplatzAdresse);
        fs.mitfahrerRouten = opt.mitfahrerRouten || [];
        fs.letzteEtappeArbeitsplatzKm = Number(opt.letzteEtappeArbeitsplatzKm) || 0;
        fs.letzteEtappeArbeitsplatzMinuten = Number(opt.letzteEtappeArbeitsplatzMinuten) || 0;
        fs.letzteEtappeArbeitsplatzSekunden = Number(opt.letzteEtappeArbeitsplatzSekunden) || 0;
        fs.gesamtEntfernungKm = Number(opt.gesamtEntfernungKm) || 0;
        fs.gesamtZeitdauerMinuten = Number(opt.gesamtZeitdauerMinuten) || 0;
        fs.berechnetAm = now;
        fs.updatedAt = now;
        anyChanged = true;
      }
    }
    resultStrecken.push(fs);
  }

  return { fahrstrecken: resultStrecken, anyChanged: anyChanged };
}

/**
 * Aktualisiert nach einer Adressänderung einer Person serverseitig selektiv
 * NUR die betroffenen Fahrgemeinschaften, betroffenen Fahrstreckenzeiträume und deren Monatsabrechnungen.
 */
function recalculateAffectedFahrgemeinschaftenForPersonServer(ss, personId) {
  if (!ss || !personId) return;
  var fgSheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
  if (!fgSheet) return;
  var fgData = fgSheet.getDataRange().getValues();
  if (fgData.length <= 1) return;

  var headers = fgData[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colId = headers.indexOf('id');
  var colVon = headers.indexOf('datumvon');
  var colBis = headers.indexOf('datumbis');
  var colGesamtKm = headers.indexOf('gesamtentfernungkm');
  var colGesamtMin = headers.indexOf('gesamtzeitdauerminuten');
  var colUpdated = headers.indexOf('updatedat');

  var personMap = readPersonMapRaw(ss);
  var teilnehmerByFg = getTeilnehmerByFahrgemeinschaftMap(ss);
  var fahrstreckenByFg = getFahrstreckenByFahrgemeinschaftMap(ss);
  var abrechnungenByFg = getMonatsabrechnungenByFahrgemeinschaftMap(ss);
  var now = new Date().toISOString();
  var anyUpdated = false;

  for (var i = 1; i < fgData.length; i++) {
    var row = fgData[i];
    var fgId = String((colId !== -1 ? row[colId] : row[0]) || '').trim();
    if (!fgId) continue;
    var tData = teilnehmerByFg[fgId];
    if (!tData || tData.teilnehmerIds.indexOf(personId) === -1) continue;

    var dVon = normalizeGermanDateCellServer(colVon !== -1 ? row[colVon] : row[3]);
    var dBis = normalizeGermanDateCellServer(colBis !== -1 ? row[colBis] : row[4]);
    var synced = syncFahrstreckenForFahrgemeinschaftServer(
      ss, fgId, dVon, dBis, tData.teilnehmer, fahrstreckenByFg[fgId] || [], personMap, false
    );
    if (!synced.anyChanged) continue;

    saveFahrstreckenForFahrgemeinschaft(ss, fgId, synced.fahrstrecken, personMap, now);
    var activeFs = synced.fahrstrecken.length > 0 ? synced.fahrstrecken[synced.fahrstrecken.length - 1] : null;
    if (activeFs) {
      if (colGesamtKm !== -1) fgSheet.getRange(i + 1, colGesamtKm + 1).setValue(activeFs.gesamtEntfernungKm || 0);
      if (colGesamtMin !== -1) fgSheet.getRange(i + 1, colGesamtMin + 1).setValue(activeFs.gesamtZeitdauerMinuten || 0);
      if (colUpdated !== -1) fgSheet.getRange(i + 1, colUpdated + 1).setValue(now);
    }

    // Alle relevanten Monatsabrechnungen dieser FG neu berechnen
    var existingAbr = abrechnungenByFg[fgId] || [];
    var monateSet = {};
    var completed = getAbgeschlosseneMonateImZeitraumServer(dVon, dBis);
    for (var c = 0; c < completed.length; c++) {
      monateSet[('0' + completed[c].monatZahl).slice(-2) + '/' + completed[c].jahr] = completed[c];
    }
    for (var e = 0; e < existingAbr.length; e++) {
      if (isMonatInGueltigkeitszeitraumServer(dVon, dBis, existingAbr[e].monatZahl, existingAbr[e].jahr)) {
        monateSet[existingAbr[e].monat] = { monatZahl: existingAbr[e].monatZahl, jahr: existingAbr[e].jahr };
      }
    }
    var recalcAbr = [];
    for (var mk in monateSet) {
      if (!Object.prototype.hasOwnProperty.call(monateSet, mk)) continue;
      recalcAbr.push(
        calculateServerMonatsAbrechnung(
          fgId, dVon, dBis, tData.fahrerId, tData.mitfahrerIds,
          activeFs ? activeFs.mitfahrerRouten : [], activeFs ? activeFs.gesamtEntfernungKm : 0,
          personMap, monateSet[mk].monatZahl, monateSet[mk].jahr, synced.fahrstrecken
        )
      );
    }
    recalcAbr.sort(function(a, b) { return b.jahr !== a.jahr ? b.jahr - a.jahr : b.monatZahl - a.monatZahl; });
    saveMonatsabrechnungenForFahrgemeinschaft(ss, fgId, recalcAbr, now);
    anyUpdated = true;
  }

  if (anyUpdated) SpreadsheetApp.flush();
}

/**
 * Liest alle Monatsabrechnungen aus dem eigenen Tabellenblatt 'Monatsabrechnungen'
 * (optional gefiltert nach fahrgemeinschaftId und/oder monat).
 */
function getAllMonatsabrechnungen(filterFahrgemeinschaftId, filterMonat) {
  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var map = getMonatsabrechnungenByFahrgemeinschaftMap(ss);
  var cleanFg = String(filterFahrgemeinschaftId || '').trim();
  var cleanMonat = String(filterMonat || '').trim();

  var list = [];
  if (cleanFg) {
    list = map[cleanFg] || [];
  } else {
    for (var fgId in map) {
      if (Object.prototype.hasOwnProperty.call(map, fgId)) {
        list = list.concat(map[fgId]);
      }
    }
  }

  if (cleanMonat) {
    list = list.filter(function(a) { return String(a.monat || '').trim() === cleanMonat; });
  }
  return list;
}

/**
 * Liest das Tabellenblatt 'Monatsabrechnungen' und gruppiert die Abrechnungen nach fahrgemeinschaftId.
 */
function getMonatsabrechnungenByFahrgemeinschaftMap(ss) {
  var result = {};
  if (!ss) return result;
  var sheet = ss.getSheetByName(SHEET_MONATSABRECHNUNGEN);
  if (!sheet) return result;
  var data = sheet.getDataRange().getValues();
  if (data.length <= 1) return result;

  var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colId = headers.indexOf('id');
  var colFgId = headers.indexOf('fahrgemeinschaftid');
  var colMonat = headers.indexOf('monat');
  var colMonatZahl = headers.indexOf('monatzahl');
  var colJahr = headers.indexOf('jahr');
  var colZeitraumVon = headers.indexOf('zeitraumvon');
  var colZeitraumBis = headers.indexOf('zeitraumbis');
  var colFahrttage = headers.indexOf('anzahlfahrttage');
  var colFeiertageWerktags = headers.indexOf('anzahlfeiertagewerktags');
  var colFeiertageListe = headers.indexOf('feiertageliste');
  var colFahrerId = headers.indexOf('fahrerid');
  var colFahrerName = headers.indexOf('fahrername');
  var colKostenProKm = headers.indexOf('kostenprokm');
  var colStreckeEinfach = headers.indexOf('verguetungsstreckekmeinfach');
  var colStreckeTag = headers.indexOf('verguetungsstreckekmhinundruecktag');
  var colVerguetungTag = headers.indexOf('verguetungfahrerprotag');
  var colGesamtKosten = headers.indexOf('gesamtkosten');
  var colMitfahrerAufteilung = headers.indexOf('mitfahreraufteilung');
  var colStreckenDetails = headers.indexOf('streckendetails');
  var colFahrerAufteilung = headers.indexOf('fahreraufteilung');
  var colTeilzeitraeume = headers.indexOf('teilzeitraeume');
  var colBerechnetAm = headers.indexOf('berechnetam');
  var colUpdatedAt = headers.indexOf('updatedat');

  for (var i = 1; i < data.length; i++) {
    var row = data[i];
    var fgId = String((colFgId !== -1 ? row[colFgId] : row[1]) || '').trim();
    var rawMonat = colMonat !== -1 ? row[colMonat] : row[2];
    var rawMonatZahl = Number(colMonatZahl !== -1 ? row[colMonatZahl] : 0) || 0;
    var rawJahr = Number(colJahr !== -1 ? row[colJahr] : 0) || 0;
    var monat = normalizeMonatJahrServer(rawMonat, rawMonatZahl, rawJahr);
    if (!fgId || !monat) continue;
    var resolvedMonatZahl = (rawMonatZahl >= 1 && rawMonatZahl <= 12) ? rawMonatZahl : (Number(monat.split('/')[0]) || 1);
    var resolvedJahr = (rawJahr >= 1900 && rawJahr <= 2200) ? rawJahr : (Number(monat.split('/')[1]) || new Date().getFullYear());

    var feiertageListe = [];
    if (colFeiertageListe !== -1 && row[colFeiertageListe]) {
      var rawFl = String(row[colFeiertageListe]).trim();
      if (rawFl.indexOf('[') === 0) {
        try {
          var parsedFl = JSON.parse(rawFl);
          if (Array.isArray(parsedFl)) feiertageListe = parsedFl;
        } catch (_) {}
      } else if (rawFl) {
        feiertageListe = rawFl.split(';').map(function(s) { return s.trim(); }).filter(Boolean);
      }
    }

    var mitfahrerAufteilung = [];
    if (colMitfahrerAufteilung !== -1 && row[colMitfahrerAufteilung]) {
      try {
        var parsedMa = JSON.parse(String(row[colMitfahrerAufteilung]));
        if (Array.isArray(parsedMa)) mitfahrerAufteilung = parsedMa;
      } catch (_) {}
    }

    var streckenDetails = [];
    if (colStreckenDetails !== -1 && row[colStreckenDetails]) {
      try {
        var parsedSd = JSON.parse(String(row[colStreckenDetails]));
        if (Array.isArray(parsedSd)) streckenDetails = parsedSd;
      } catch (_) {}
    }

    var fahrerAufteilung = [];
    if (colFahrerAufteilung !== -1 && row[colFahrerAufteilung]) {
      try {
        var parsedFa = JSON.parse(String(row[colFahrerAufteilung]));
        if (Array.isArray(parsedFa)) fahrerAufteilung = parsedFa;
      } catch (_) {}
    }

    var teilzeitraeume = [];
    if (colTeilzeitraeume !== -1 && row[colTeilzeitraeume]) {
      try {
        var parsedTz = JSON.parse(String(row[colTeilzeitraeume]));
        if (Array.isArray(parsedTz)) teilzeitraeume = parsedTz;
      } catch (_) {}
    }

    var abr = {
      id: String((colId !== -1 ? row[colId] : (fgId + '_' + monat)) || ''),
      fahrgemeinschaftId: fgId,
      monat: monat,
      monatZahl: resolvedMonatZahl,
      jahr: resolvedJahr,
      zeitraumVon: normalizeGermanDateCellServer(colZeitraumVon !== -1 ? row[colZeitraumVon] : ''),
      zeitraumBis: normalizeGermanDateCellServer(colZeitraumBis !== -1 ? row[colZeitraumBis] : ''),
      anzahlFahrttage: Number(colFahrttage !== -1 ? row[colFahrttage] : 0) || 0,
      anzahlFeiertageWerktags: Number(colFeiertageWerktags !== -1 ? row[colFeiertageWerktags] : 0) || 0,
      feiertageListe: feiertageListe,
      fahrerId: String((colFahrerId !== -1 ? row[colFahrerId] : '') || ''),
      fahrerName: String((colFahrerName !== -1 ? row[colFahrerName] : '') || ''),
      kostenProKm: Number(String((colKostenProKm !== -1 ? row[colKostenProKm] : 0) || 0).replace(',', '.')) || 0,
      verguetungsStreckeKmEinfach: Number(String((colStreckeEinfach !== -1 ? row[colStreckeEinfach] : 0) || 0).replace(',', '.')) || 0,
      verguetungsStreckeKmHinUndRueckTag: Number(String((colStreckeTag !== -1 ? row[colStreckeTag] : 0) || 0).replace(',', '.')) || 0,
      verguetungFahrerProTag: Number(String((colVerguetungTag !== -1 ? row[colVerguetungTag] : 0) || 0).replace(',', '.')) || 0,
      gesamtKosten: Number(String((colGesamtKosten !== -1 ? row[colGesamtKosten] : 0) || 0).replace(',', '.')) || 0,
      mitfahrerAufteilung: mitfahrerAufteilung,
      streckenDetails: streckenDetails,
      fahrerAufteilung: fahrerAufteilung,
      teilzeitraeume: teilzeitraeume,
      berechnetAm: String((colBerechnetAm !== -1 ? row[colBerechnetAm] : '') || ''),
      updatedAt: String((colUpdatedAt !== -1 ? row[colUpdatedAt] : '') || '')
    };

    if (!result[fgId]) {
      result[fgId] = [];
    }
    result[fgId].push(abr);
  }

  for (var key in result) {
    if (Object.prototype.hasOwnProperty.call(result, key)) {
      result[key].sort(function(a, b) {
        if (b.jahr !== a.jahr) return b.jahr - a.jahr;
        return b.monatZahl - a.monatZahl;
      });
    }
  }

  return result;
}

/**
 * Speichert alle übergebenen Monatsabrechnungen einer Fahrgemeinschaft
 * im eigenen Tabellenblatt 'Monatsabrechnungen' (spaltenbasiert anhand Header-Namen).
 */
function saveMonatsabrechnungenForFahrgemeinschaft(ss, fgId, monatsAbrechnungen, timestamp) {
  if (!ss || !fgId || !Array.isArray(monatsAbrechnungen)) return;
  var sheet = ss.getSheetByName(SHEET_MONATSABRECHNUNGEN);
  if (!sheet) return;

  var now = timestamp || new Date().toISOString();

  // Bestehende Zeilen für diese Fahrgemeinschaft entfernen (von unten nach oben)
  var data = sheet.getDataRange().getValues();
  var headers = data.length > 0 ? data[0].map(function(h) { return String(h).trim().toLowerCase(); }) : [];
  if (data.length > 1) {
    var colFgId = headers.indexOf('fahrgemeinschaftid');
    if (colFgId === -1) colFgId = 1;
    for (var i = data.length - 1; i >= 1; i--) {
      if (String(data[i][colFgId] || '').trim() === fgId) {
        sheet.deleteRow(i + 1);
      }
    }
  }

  var idxMonat = headers.indexOf('monat');
  var idxVon = headers.indexOf('zeitraumvon');
  var idxBis = headers.indexOf('zeitraumbis');

  var seenMonate = {};
  for (var a = 0; a < monatsAbrechnungen.length; a++) {
    var abr = monatsAbrechnungen[a];
    if (!abr) continue;
    var monatStr = normalizeMonatJahrServer(abr.monat, abr.monatZahl, abr.jahr);
    if (!monatStr || seenMonate[monatStr]) continue;
    seenMonate[monatStr] = true;

    var rowId = fgId + '_' + monatStr;
    var monatZahl = Number(abr.monatZahl) || Number(monatStr.split('/')[0]) || 1;
    var jahr = Number(abr.jahr) || Number(monatStr.split('/')[1]) || new Date().getFullYear();

    var valueByHeader = {
      id: rowId,
      fahrgemeinschaftid: fgId,
      monat: monatStr,
      monatzahl: monatZahl,
      jahr: jahr,
      zeitraumvon: normalizeGermanDateCellServer(abr.zeitraumVon || ''),
      zeitraumbis: normalizeGermanDateCellServer(abr.zeitraumBis || ''),
      anzahlfahrttage: Number(abr.anzahlFahrttage) || 0,
      anzahlfeiertagewerktags: Number(abr.anzahlFeiertageWerktags) || 0,
      feiertageliste: JSON.stringify(Array.isArray(abr.feiertageListe) ? abr.feiertageListe : []),
      fahrerid: String(abr.fahrerId || ''),
      fahrername: String(abr.fahrerName || ''),
      kostenprokm: Number(abr.kostenProKm) || 0,
      verguetungsstreckekmeinfach: Number(abr.verguetungsStreckeKmEinfach) || 0,
      verguetungsstreckekmhinundruecktag: Number(abr.verguetungsStreckeKmHinUndRueckTag) || 0,
      verguetungfahrerprotag: Number(abr.verguetungFahrerProTag) || 0,
      gesamtkosten: Number(abr.gesamtKosten) || 0,
      mitfahreraufteilung: JSON.stringify(Array.isArray(abr.mitfahrerAufteilung) ? abr.mitfahrerAufteilung : []),
      streckendetails: JSON.stringify(Array.isArray(abr.streckenDetails) ? abr.streckenDetails : []),
      fahreraufteilung: JSON.stringify(Array.isArray(abr.fahrerAufteilung) ? abr.fahrerAufteilung : []),
      teilzeitraeume: JSON.stringify(Array.isArray(abr.teilzeitraeume) ? abr.teilzeitraeume : []),
      berechnetam: String(abr.berechnetAm || now),
      updatedat: now
    };

    var rowValues;
    if (headers.length > 0) {
      rowValues = new Array(headers.length);
      for (var hc = 0; hc < headers.length; hc++) {
        rowValues[hc] = Object.prototype.hasOwnProperty.call(valueByHeader, headers[hc]) ? valueByHeader[headers[hc]] : '';
      }
    } else {
      rowValues = [
        valueByHeader.id, valueByHeader.fahrgemeinschaftid, valueByHeader.monat, valueByHeader.monatzahl, valueByHeader.jahr,
        valueByHeader.zeitraumvon, valueByHeader.zeitraumbis, valueByHeader.anzahlfahrttage, valueByHeader.anzahlfeiertagewerktags,
        valueByHeader.feiertageliste, valueByHeader.fahrerid, valueByHeader.fahrername, valueByHeader.kostenprokm,
        valueByHeader.verguetungsstreckekmeinfach, valueByHeader.verguetungsstreckekmhinundruecktag, valueByHeader.verguetungfahrerprotag,
        valueByHeader.gesamtkosten, valueByHeader.mitfahreraufteilung, valueByHeader.streckendetails,
        valueByHeader.fahreraufteilung, valueByHeader.teilzeitraeume, valueByHeader.berechnetam, valueByHeader.updatedat
      ];
    }

    // Als Text formatieren, damit Google Sheets 'MM/JJJJ' bzw. 'TT.MM.JJJJ' nicht in ein Datum umwandelt
    var newRowIdx = sheet.getLastRow() + 1;
    if (idxMonat !== -1) sheet.getRange(newRowIdx, idxMonat + 1).setNumberFormat('@');
    else sheet.getRange(newRowIdx, 3).setNumberFormat('@');
    if (idxVon !== -1) sheet.getRange(newRowIdx, idxVon + 1).setNumberFormat('@');
    if (idxBis !== -1) sheet.getRange(newRowIdx, idxBis + 1).setNumberFormat('@');
    sheet.getRange(newRowIdx, 1, 1, rowValues.length).setValues([rowValues]);
  }
}

/**
 * Normalisiert einen Monat (auch wenn Google Sheets 'MM/JJJJ' automatisch als Date gespeichert hat)
 * zuverlässig in die Notation MM/JJJJ (z. B. '11/2026').
 */
function normalizeMonatJahrServer(rawMonat, monatZahl, jahr) {
  var mNum = Number(monatZahl) || 0;
  var yNum = Number(jahr) || 0;

  if (rawMonat instanceof Date && !isNaN(rawMonat.getTime())) {
    if (mNum >= 1 && mNum <= 12 && yNum >= 1900 && yNum <= 2200) {
      return ('0' + mNum).slice(-2) + '/' + yNum;
    }
    return ('0' + (rawMonat.getMonth() + 1)).slice(-2) + '/' + rawMonat.getFullYear();
  }

  var str = String(rawMonat || '').trim();
  var strictMatch = str.match(/^(\d{1,2})\s*[\/.\-]\s*(\d{4})$/);
  if (strictMatch) {
    var sm = Number(strictMatch[1]);
    var sy = Number(strictMatch[2]);
    if (sm >= 1 && sm <= 12 && sy >= 1900 && sy <= 2200) {
      return ('0' + sm).slice(-2) + '/' + sy;
    }
  }

  if (mNum >= 1 && mNum <= 12 && yNum >= 1900 && yNum <= 2200) {
    return ('0' + mNum).slice(-2) + '/' + yNum;
  }

  var parsedDt = parseGermanOrIsoDateServer(str);
  if (parsedDt && !isNaN(parsedDt.getTime())) {
    return ('0' + (parsedDt.getMonth() + 1)).slice(-2) + '/' + parsedDt.getFullYear();
  }

  return str;
}

function normalizeGermanDateCellServer(rawVal) {
  if (rawVal instanceof Date && !isNaN(rawVal.getTime())) {
    return formatDeDateServer(rawVal);
  }
  var str = String(rawVal || '').trim();
  if (!str) return '';
  if (/^\d{1,2}\.\d{1,2}\.\d{4}$/.test(str)) {
    return str;
  }
  var parsed = parseGermanOrIsoDateServer(str);
  if (parsed && !isNaN(parsed.getTime())) {
    return formatDeDateServer(parsed);
  }
  return str;
}

/**
 * Berechnet serverseitig das Datum des Ostersonntags für ein Jahr (Gauß/Meeus)
 */
function calculateEasterSundayServer(year) {
  var a = year % 19;
  var b = Math.floor(year / 100);
  var c = year % 100;
  var d = Math.floor(b / 4);
  var e = b % 4;
  var f = Math.floor((b + 8) / 25);
  var g = Math.floor((b - f + 1) / 3);
  var h = (19 * a + b - d - g + 15) % 30;
  var i = Math.floor(c / 4);
  var k = c % 4;
  var l = (32 + 2 * e + 2 * i - h - k) % 7;
  var m = Math.floor((a + 11 * h + 22 * l) / 451);
  var month = Math.floor((h + l - 7 * m + 114) / 31);
  var day = ((h + l - 7 * m + 114) % 31) + 1;
  return new Date(year, month - 1, day);
}

function getFeiertageMapForYearServer(year) {
  var easter = calculateEasterSundayServer(year);
  function addDays(base, days) {
    return new Date(base.getFullYear(), base.getMonth(), base.getDate() + days);
  }
  function keyOf(dt) {
    var d = ('0' + dt.getDate()).slice(-2);
    var m = ('0' + (dt.getMonth() + 1)).slice(-2);
    return d + '.' + m + '.' + dt.getFullYear();
  }
  var map = {};
  map[keyOf(new Date(year, 0, 1))] = 'Neujahr';
  map[keyOf(addDays(easter, -2))] = 'Karfreitag';
  map[keyOf(addDays(easter, 1))] = 'Ostermontag';
  map[keyOf(new Date(year, 4, 1))] = 'Tag der Arbeit';
  map[keyOf(addDays(easter, 39))] = 'Christi Himmelfahrt';
  map[keyOf(addDays(easter, 50))] = 'Pfingstmontag';
  map[keyOf(new Date(year, 9, 3))] = 'Tag der Deutschen Einheit';
  map[keyOf(new Date(year, 11, 25))] = '1. Weihnachtsfeiertag';
  map[keyOf(new Date(year, 11, 26))] = '2. Weihnachtsfeiertag';
  return map;
}

function parseGermanOrIsoDateServer(raw) {
  var clean = String(raw || '').trim();
  if (!clean) return null;
  var deMatch = clean.match(/^(\d{1,2})\.(\d{1,2})\.(\d{4})$/);
  if (deMatch) {
    return new Date(Number(deMatch[3]), Number(deMatch[2]) - 1, Number(deMatch[1]));
  }
  var parsed = new Date(clean);
  if (!isNaN(parsed.getTime())) {
    return new Date(parsed.getFullYear(), parsed.getMonth(), parsed.getDate());
  }
  return null;
}

function formatDeDateServer(dt) {
  var d = ('0' + dt.getDate()).slice(-2);
  var m = ('0' + (dt.getMonth() + 1)).slice(-2);
  return d + '.' + m + '.' + dt.getFullYear();
}

function countFahrttageInRangeServer(startDt, endDt) {
  var fahrttage = 0;
  var feiertageWerktags = 0;
  var feiertageListe = [];
  if (!startDt || !endDt || startDt.getTime() > endDt.getTime()) {
    return { fahrttage: 0, feiertageWerktags: 0, feiertageListe: [] };
  }
  var feiertageByYear = {};
  for (var d = new Date(startDt.getFullYear(), startDt.getMonth(), startDt.getDate());
       d.getTime() <= endDt.getTime();
       d = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1)) {
    var wd = d.getDay();
    if (wd >= 1 && wd <= 5) {
      var y = d.getFullYear();
      if (!feiertageByYear[y]) feiertageByYear[y] = getFeiertageMapForYearServer(y);
      var key = formatDeDateServer(d);
      if (feiertageByYear[y][key]) {
        feiertageWerktags++;
        feiertageListe.push(key + ' (' + feiertageByYear[y][key] + ')');
      } else {
        fahrttage++;
      }
    }
  }
  return {
    fahrttage: fahrttage,
    feiertageWerktags: feiertageWerktags,
    feiertageListe: feiertageListe
  };
}

/**
 * Berechnet serverseitig eine zeitlich abgegrenzte Monatsabrechnung für eine Fahrgemeinschaft
 * und einen Monat (MM/JJJJ). Berücksichtigt mehrere Fahrstreckenzeiträume, Ein-/Austritte,
 * Adresswechsel sowie Fahrerwechsel innerhalb des Monats.
 */
function calculateServerMonatsAbrechnung(fgId, datumVon, datumBis, fahrerId, mitfahrerIds, mitfahrerRouten, gesamtKm, personMap, monatZahl, jahr, fahrstrecken) {
  var monatStr = ('0' + monatZahl).slice(-2) + '/' + jahr;
  var monthStart = new Date(jahr, monatZahl - 1, 1);
  var monthEnd = new Date(jahr, monatZahl, 0);

  var fgStart = parseGermanOrIsoDateServer(datumVon);
  var fgEnd = parseGermanOrIsoDateServer(datumBis);
  var effectiveStart = (fgStart && fgStart.getTime() > monthStart.getTime()) ? fgStart : monthStart;
  var effectiveEnd = (fgEnd && fgEnd.getTime() < monthEnd.getTime()) ? fgEnd : monthEnd;

  var totalCal = countFahrttageInRangeServer(effectiveStart, effectiveEnd);
  var anzahlFahrttage = totalCal.fahrttage;
  var anzahlFeiertageWerktags = totalCal.feiertageWerktags;
  var feiertageListe = totalCal.feiertageListe;

  var zeitraumVon = effectiveStart.getTime() <= effectiveEnd.getTime() ? formatDeDateServer(effectiveStart) : formatDeDateServer(monthStart);
  var zeitraumBis = effectiveStart.getTime() <= effectiveEnd.getTime() ? formatDeDateServer(effectiveEnd) : formatDeDateServer(monthEnd);

  var effectiveSlices = [];
  if (Array.isArray(fahrstrecken) && fahrstrecken.length > 0) {
    effectiveSlices = fahrstrecken.slice();
  } else {
    effectiveSlices = [{
      id: fgId + '_default',
      fahrgemeinschaftId: fgId,
      datumVon: datumVon || zeitraumVon,
      datumBis: datumBis || zeitraumBis,
      grund: 'Beginn Fahrgemeinschaft',
      fahrerId: fahrerId,
      fahrerName: (personMap[fahrerId] && personMap[fahrerId].name) || '',
      mitfahrerRouten: Array.isArray(mitfahrerRouten) ? mitfahrerRouten : [],
      letzteEtappeArbeitsplatzKm: 0,
      gesamtEntfernungKm: Number(gesamtKm) || 0
    }];
  }

  var streckenDetails = [];
  var teilzeitraeume = [];
  var fahrerAcc = {};
  var fahrerOrder = [];
  var mitfahrerAcc = {};
  var mitfahrerOrder = [];

  var totalMonatsKosten = 0;
  var gewichteteKmEinfachSumme = 0;
  var aktiveTageMitKosten = 0;
  var streckeNrCounter = 0;

  for (var s = 0; s < effectiveSlices.length; s++) {
    var fs = effectiveSlices[s];
    if (!fs) continue;
    var fsStart = parseGermanOrIsoDateServer(fs.datumVon) || effectiveStart;
    var fsEnd = parseGermanOrIsoDateServer(fs.datumBis) || effectiveEnd;

    var sliceStart = fsStart.getTime() > effectiveStart.getTime() ? fsStart : effectiveStart;
    var sliceEnd = fsEnd.getTime() < effectiveEnd.getTime() ? fsEnd : effectiveEnd;
    if (sliceStart.getTime() > sliceEnd.getTime()) continue;

    var sliceCal = countFahrttageInRangeServer(sliceStart, sliceEnd);
    var sliceTage = sliceCal.fahrttage;
    if (sliceTage <= 0) continue;

    var sliceVonStr = formatDeDateServer(sliceStart);
    var sliceBisStr = formatDeDateServer(sliceEnd);

    var sliceFahrerId = String(fs.fahrerId || fahrerId || '').trim();
    var sliceFahrerObj = personMap[sliceFahrerId] || {};
    var sliceFahrerName = String(sliceFahrerObj.name || fs.fahrerName || '').trim();
    var sliceFahrerAdr = getPersonAdresseForDateServer(sliceFahrerObj, sliceStart);
    var sliceKostenProKm = Number(sliceFahrerObj.kostenProKm) || 0;

    var sliceRouten = Array.isArray(fs.mitfahrerRouten) ? fs.mitfahrerRouten.slice() : [];
    sliceRouten.sort(function(a, b) { return (Number(a.reihenfolge) || 0) - (Number(b.reihenfolge) || 0); });

    var routeByMitfahrer = {};
    var sliceMitfahrerList = [];
    var seenSliceM = {};
    for (var r = 0; r < sliceRouten.length; r++) {
      var rItem = sliceRouten[r];
      if (!rItem || !rItem.mitfahrerId) continue;
      routeByMitfahrer[rItem.mitfahrerId] = rItem;
      if (!seenSliceM[rItem.mitfahrerId] && personMap[rItem.mitfahrerId]) {
        seenSliceM[rItem.mitfahrerId] = true;
        sliceMitfahrerList.push(personMap[rItem.mitfahrerId]);
      }
    }
    if (sliceMitfahrerList.length === 0 && (!Array.isArray(fahrstrecken) || fahrstrecken.length === 0)) {
      for (var lm = 0; lm < (mitfahrerIds || []).length; lm++) {
        var lmId = mitfahrerIds[lm];
        if (lmId && !seenSliceM[lmId] && personMap[lmId]) {
          seenSliceM[lmId] = true;
          sliceMitfahrerList.push(personMap[lmId]);
        }
      }
    }

    var sliceKmEinfach = 0;
    var sliceVerguetungTag = 0;

    for (var idx = 0; idx < sliceMitfahrerList.length; idx++) {
      var startMitfahrer = sliceMitfahrerList[idx];
      var startAdr = getPersonAdresseForDateServer(startMitfahrer, sliceStart);
      var isLast = (idx === sliceMitfahrerList.length - 1);
      var anzahlMitfahrende = idx + 1;
      var mitfahrendeAufStrecke = sliceMitfahrerList.slice(0, anzahlMitfahrende);

      var streckeKm = 0;
      var nachPersonId = '';
      var nachLabel = 'Arbeitsplatz';
      var nachAdresse = '';

      if (!isLast) {
        var nextMitfahrer = sliceMitfahrerList[idx + 1];
        var nextAdr = getPersonAdresseForDateServer(nextMitfahrer, sliceStart);
        var routeToNext = routeByMitfahrer[nextMitfahrer.id];
        streckeKm = routeToNext ? (Number(routeToNext.entfernungKm) || 0) : 0;
        nachPersonId = nextMitfahrer.id;
        nachLabel = nextMitfahrer.name || '';
        nachAdresse = nextAdr.adresse || nextMitfahrer.adresse || '';
      } else {
        nachLabel = 'Arbeitsplatz';
        nachAdresse = startAdr.arbeitsplatzAdresse || sliceFahrerAdr.arbeitsplatzAdresse || fs.zielAdresse || '';
        var explicitLastKm = Number(fs.letzteEtappeArbeitsplatzKm) || 0;
        if (Number(startAdr.entfernungWohnortArbeitsplatz) > 0) {
          streckeKm = Number(startAdr.entfernungWohnortArbeitsplatz);
        } else if (explicitLastKm > 0) {
          streckeKm = explicitLastKm;
        } else if (Number(fs.gesamtEntfernungKm) > 0) {
          var sumPickups = 0;
          for (var pk = 0; pk < sliceRouten.length; pk++) {
            sumPickups += Number(sliceRouten[pk].entfernungKm) || 0;
          }
          var rest = Number(fs.gesamtEntfernungKm) - sumPickups;
          if (rest > 0) streckeKm = Math.round(rest * 10) / 10;
        }
      }

      var verguetungEinfach = sliceKostenProKm * streckeKm;
      var verguetungHinUndRueckTag = verguetungEinfach * 2;
      var verguetungMonat = verguetungHinUndRueckTag * sliceTage;

      var proMitfahrerEinfach = anzahlMitfahrende > 0 ? (verguetungEinfach / anzahlMitfahrende) : 0;
      var proMitfahrerHinUndRueckTag = proMitfahrerEinfach * 2;
      var proMitfahrerMonat = proMitfahrerHinUndRueckTag * sliceTage;

      sliceKmEinfach += streckeKm;
      sliceVerguetungTag += verguetungHinUndRueckTag;

      for (var mf = 0; mf < mitfahrendeAufStrecke.length; mf++) {
        var mfObj = mitfahrendeAufStrecke[mf];
        if (!mitfahrerAcc[mfObj.id]) {
          mitfahrerAcc[mfObj.id] = {
            mitfahrerId: mfObj.id,
            mitfahrerName: mfObj.name || '',
            anzahlFahrttage: 0,
            gesamtKostenMonat: 0
          };
          mitfahrerOrder.push(mfObj.id);
        }
        mitfahrerAcc[mfObj.id].gesamtKostenMonat += proMitfahrerMonat;
      }

      streckeNrCounter++;
      streckenDetails.push({
        streckeNr: streckeNrCounter,
        vonPersonId: startMitfahrer.id,
        vonPersonName: startMitfahrer.name || '',
        vonAdresse: startAdr.adresse || startMitfahrer.adresse || '',
        nachPersonId: nachPersonId,
        nachLabel: nachLabel,
        nachAdresse: nachAdresse,
        nachIstArbeitsplatz: isLast,
        entfernungKm: Math.round(streckeKm * 10) / 10,
        kostenProKm: sliceKostenProKm,
        anzahlMitfahrende: anzahlMitfahrende,
        mitfahrendeIds: mitfahrendeAufStrecke.map(function(p) { return p.id; }),
        mitfahrendeNamen: mitfahrendeAufStrecke.map(function(p) { return p.name || ''; }),
        verguetungFahrerEinfach: verguetungEinfach,
        verguetungFahrerHinUndRueckTag: verguetungHinUndRueckTag,
        verguetungFahrerMonat: verguetungMonat,
        kostenProMitfahrerEinfach: proMitfahrerEinfach,
        kostenProMitfahrerHinUndRueckTag: proMitfahrerHinUndRueckTag,
        kostenProMitfahrerMonat: proMitfahrerMonat,
        zeitraumVon: sliceVonStr,
        zeitraumBis: sliceBisStr,
        anzahlFahrttage: sliceTage,
        fahrerName: sliceFahrerName
      });
    }

    // Fahrttage für alle in diesem Teilzeitraum aktiven Mitfahrer einmalig addieren
    for (var sm = 0; sm < sliceMitfahrerList.length; sm++) {
      var smObj = sliceMitfahrerList[sm];
      if (!mitfahrerAcc[smObj.id]) {
        mitfahrerAcc[smObj.id] = {
          mitfahrerId: smObj.id,
          mitfahrerName: smObj.name || '',
          anzahlFahrttage: 0,
          gesamtKostenMonat: 0
        };
        mitfahrerOrder.push(smObj.id);
      }
      mitfahrerAcc[smObj.id].anzahlFahrttage += sliceTage;
    }

    var sliceMonatsKosten = sliceVerguetungTag * sliceTage;
    totalMonatsKosten += sliceMonatsKosten;
    gewichteteKmEinfachSumme += sliceKmEinfach * sliceTage;
    aktiveTageMitKosten += sliceTage;

    if (sliceFahrerId) {
      if (!fahrerAcc[sliceFahrerId]) {
        fahrerAcc[sliceFahrerId] = {
          fahrerId: sliceFahrerId,
          fahrerName: sliceFahrerName,
          kostenProKm: sliceKostenProKm,
          anzahlFahrttage: 0,
          gesamtVerguetungMonat: 0
        };
        fahrerOrder.push(sliceFahrerId);
      }
      fahrerAcc[sliceFahrerId].anzahlFahrttage += sliceTage;
      fahrerAcc[sliceFahrerId].gesamtVerguetungMonat += sliceMonatsKosten;
    }

    teilzeitraeume.push({
      fahrstreckeId: String(fs.id || ''),
      zeitraumVon: sliceVonStr,
      zeitraumBis: sliceBisStr,
      grund: String(fs.grund || ''),
      anzahlFahrttage: sliceTage,
      anzahlFeiertageWerktags: sliceCal.feiertageWerktags || 0,
      feiertageListe: sliceCal.feiertageListe || [],
      fahrerId: sliceFahrerId,
      fahrerName: sliceFahrerName,
      kostenProKm: sliceKostenProKm,
      verguetungsStreckeKmEinfach: Math.round(sliceKmEinfach * 10) / 10,
      verguetungsStreckeKmHinUndRueckTag: Math.round(sliceKmEinfach * 2 * 10) / 10,
      verguetungFahrerProTag: sliceVerguetungTag,
      gesamtKosten: sliceMonatsKosten
    });
  }

  var mitfahrerAufteilung = [];
  for (var ma = 0; ma < mitfahrerOrder.length; ma++) {
    var mInfo = mitfahrerAcc[mitfahrerOrder[ma]];
    var mTage = mInfo.anzahlFahrttage || 0;
    var avgTagHinUndRueck = mTage > 0 ? (mInfo.gesamtKostenMonat / mTage) : 0;
    mitfahrerAufteilung.push({
      mitfahrerId: mInfo.mitfahrerId,
      mitfahrerName: mInfo.mitfahrerName,
      reihenfolge: ma + 1,
      anzahlFahrttage: mTage,
      kostenProTagEinfach: avgTagHinUndRueck / 2,
      kostenProTagHinUndRueck: avgTagHinUndRueck,
      gesamtKostenMonat: mInfo.gesamtKostenMonat
    });
  }

  var fahrerAufteilung = [];
  for (var fa = 0; fa < fahrerOrder.length; fa++) {
    fahrerAufteilung.push(fahrerAcc[fahrerOrder[fa]]);
  }

  var primaryFahrer = fahrerAufteilung.length > 0 ? fahrerAufteilung[0] : {
    fahrerId: fahrerId,
    fahrerName: (personMap[fahrerId] && personMap[fahrerId].name) || '',
    kostenProKm: Number(personMap[fahrerId] && personMap[fahrerId].kostenProKm) || 0
  };
  var combinedFahrerName = fahrerAufteilung.length > 1
    ? fahrerAufteilung.map(function(f) { return f.fahrerName; }).join(' / ')
    : primaryFahrer.fahrerName;

  var avgKmEinfach = aktiveTageMitKosten > 0 ? (gewichteteKmEinfachSumme / aktiveTageMitKosten) : 0;
  var avgVerguetungTag = aktiveTageMitKosten > 0 ? (totalMonatsKosten / aktiveTageMitKosten) : 0;

  var nowIso = new Date().toISOString();
  return {
    id: fgId + '_' + monatStr,
    fahrgemeinschaftId: fgId,
    monat: monatStr,
    monatZahl: monatZahl,
    jahr: jahr,
    zeitraumVon: zeitraumVon,
    zeitraumBis: zeitraumBis,
    anzahlFahrttage: anzahlFahrttage,
    anzahlFeiertageWerktags: anzahlFeiertageWerktags,
    feiertageListe: feiertageListe,
    fahrerId: primaryFahrer.fahrerId,
    fahrerName: combinedFahrerName,
    kostenProKm: primaryFahrer.kostenProKm,
    verguetungsStreckeKmEinfach: Math.round(avgKmEinfach * 10) / 10,
    verguetungsStreckeKmHinUndRueckTag: Math.round(avgKmEinfach * 2 * 10) / 10,
    verguetungFahrerProTag: avgVerguetungTag,
    gesamtKosten: totalMonatsKosten,
    mitfahrerAufteilung: mitfahrerAufteilung,
    streckenDetails: streckenDetails,
    fahrerAufteilung: fahrerAufteilung,
    teilzeitraeume: teilzeitraeume,
    berechnetAm: nowIso,
    updatedAt: nowIso
  };
}
/**
 * Prüft serverseitig, ob ein Monat (monatZahl 1..12, jahr) vollständig in der Vergangenheit liegt
 * (also strikt vor dem aktuellen Kalendermonat).
 */
function isMonatVollstaendigInVergangenheitServer(monatZahl, jahr, refDate) {
  var now = refDate || new Date();
  var curYear = now.getFullYear();
  var curMonth = now.getMonth() + 1;
  return jahr < curYear || (jahr === curYear && monatZahl < curMonth);
}

/**
 * Prüft serverseitig, ob der Monat (monatZahl 1..12, jahr) ganz oder teilweise
 * innerhalb des Gültigkeitszeitraums (datumVon..datumBis) liegt.
 */
function isMonatInGueltigkeitszeitraumServer(datumVon, datumBis, monatZahl, jahr) {
  var monthStart = new Date(jahr, monatZahl - 1, 1);
  var monthEnd = new Date(jahr, monatZahl, 0);
  var fgStart = parseGermanOrIsoDateServer(datumVon);
  var fgEnd = parseGermanOrIsoDateServer(datumBis);
  if (fgStart && monthEnd.getTime() < fgStart.getTime()) return false;
  if (fgEnd && monthStart.getTime() > fgEnd.getTime()) return false;
  return true;
}

/**
 * Liefert alle vollständig in der Vergangenheit liegenden Monate [{ monatZahl, jahr }]
 * innerhalb des Gültigkeitszeitraums (datumVon..datumBis).
 */
function getAbgeschlosseneMonateImZeitraumServer(datumVon, datumBis, refDate) {
  var now = refDate || new Date();
  var lastCompletedStart = new Date(now.getFullYear(), now.getMonth() - 1, 1);
  var fgStart = parseGermanOrIsoDateServer(datumVon);
  var fgEnd = parseGermanOrIsoDateServer(datumBis);

  if (!fgStart) {
    var lm = lastCompletedStart.getMonth() + 1;
    var ly = lastCompletedStart.getFullYear();
    if (isMonatInGueltigkeitszeitraumServer(datumVon, datumBis, lm, ly)) {
      return [{ monatZahl: lm, jahr: ly }];
    }
    return [];
  }

  var startMonth = new Date(fgStart.getFullYear(), fgStart.getMonth(), 1);
  var fgEndMonth = fgEnd ? new Date(fgEnd.getFullYear(), fgEnd.getMonth(), 1) : lastCompletedStart;
  var effectiveEndMonth = fgEndMonth.getTime() < lastCompletedStart.getTime() ? fgEndMonth : lastCompletedStart;
  if (startMonth.getTime() > effectiveEndMonth.getTime()) {
    return [];
  }

  var result = [];
  var cursor = new Date(startMonth.getFullYear(), startMonth.getMonth(), 1);
  var guard = 0;
  while (cursor.getTime() <= effectiveEndMonth.getTime() && guard < 120) {
    var m = cursor.getMonth() + 1;
    var y = cursor.getFullYear();
    if (isMonatVollstaendigInVergangenheitServer(m, y, now) &&
        isMonatInGueltigkeitszeitraumServer(datumVon, datumBis, m, y)) {
      result.push({ monatZahl: m, jahr: y });
    }
    cursor = new Date(cursor.getFullYear(), cursor.getMonth() + 1, 1);
    guard++;
  }
  return result;
}

/**
 * Löscht alle bereits vorhandenen Zeilen im Tabellenblatt 'Monatsabrechnungen',
 * deren Monat ganz oder teilweise in der Zukunft liegt (aktueller Monat oder später).
 * Kann auch direkt im Google Apps Script Editor ausgeführt werden.
 */
function deleteFutureMonatsabrechnungen() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  if (!ss) return 0;
  var sheet = ss.getSheetByName(SHEET_MONATSABRECHNUNGEN);
  if (!sheet) return 0;

  var data = sheet.getDataRange().getValues();
  if (data.length <= 1) return 0;

  var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colMonat = headers.indexOf('monat');
  var colMonatZahl = headers.indexOf('monatzahl');
  var colJahr = headers.indexOf('jahr');
  var now = new Date();
  var deleted = 0;

  for (var i = data.length - 1; i >= 1; i--) {
    var row = data[i];
    var rawMonat = colMonat !== -1 ? row[colMonat] : row[2];
    var rawM = Number(colMonatZahl !== -1 ? row[colMonatZahl] : 0) || 0;
    var rawY = Number(colJahr !== -1 ? row[colJahr] : 0) || 0;
    var normalized = normalizeMonatJahrServer(rawMonat, rawM, rawY);
    var m = (rawM >= 1 && rawM <= 12) ? rawM : (Number(normalized.split('/')[0]) || 0);
    var y = (rawY >= 1900 && rawY <= 2200) ? rawY : (Number(normalized.split('/')[1]) || 0);
    if (m >= 1 && m <= 12 && y >= 1900 && y <= 2200) {
      if (!isMonatVollstaendigInVergangenheitServer(m, y, now)) {
        sheet.deleteRow(i + 1);
        deleted++;
      }
    }
  }

  if (deleted > 0) {
    SpreadsheetApp.flush();
  }
  return deleted;
}

/**
 * Führt die Bereinigung bereits vorhandener zukünftiger/laufender Monatsabrechnungen
 * genau einmal automatisch aus, damit später manuell angestoßene Zukunfts-Abrechnungen erhalten bleiben.
 */
function cleanupExistingFutureMonatsabrechnungenOnce(ss) {
  try {
    var props = PropertiesService.getScriptProperties();
    var key = 'CLEANED_FUTURE_ABRECHNUNGEN_V1';
    if (props.getProperty(key) === 'true') return;
    deleteFutureMonatsabrechnungen();
    props.setProperty(key, 'true');
  } catch (err) {
    Logger.log('Hinweis bei Bereinigung zukünftiger Monatsabrechnungen: ' + err.toString());
  }
}

function handleSaveMonatsabrechnung(currentUser, data) {
  initSheets();
  var fgId = String(data.fahrgemeinschaftId || '').trim();
  var abr = data.monatsAbrechnung || data;
  var monatStr = normalizeMonatJahrServer(abr && abr.monat, abr && abr.monatZahl, abr && abr.jahr);

  if (!fgId || !monatStr) {
    return jsonResponse({
      success: false,
      error: 'fahrgemeinschaftId und monat (MM/JJJJ) sind erforderlich.'
    });
  }

  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var mNum = Number(abr && abr.monatZahl) || Number(monatStr.split('/')[0]) || 0;
  var yNum = Number(abr && abr.jahr) || Number(monatStr.split('/')[1]) || 0;

  // Bei Monaten ganz oder teilweise in der Zukunft prüfen, ob der Monat im Gültigkeitszeitraum der FG liegt
  if (mNum >= 1 && mNum <= 12 && yNum >= 1900 && yNum <= 2200 &&
      !isMonatVollstaendigInVergangenheitServer(mNum, yNum)) {
    var fgSheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
    if (fgSheet) {
      var fgRows = fgSheet.getDataRange().getValues();
      if (fgRows.length > 1) {
        var fgHeaders = fgRows[0].map(function(h) { return String(h).trim().toLowerCase(); });
        var cId = fgHeaders.indexOf('id');
        var cVon = fgHeaders.indexOf('datumvon');
        var cBis = fgHeaders.indexOf('datumbis');
        for (var r = 1; r < fgRows.length; r++) {
          if (String((cId !== -1 ? fgRows[r][cId] : fgRows[r][0]) || '').trim() === fgId) {
            var dVon = normalizeGermanDateCellServer(cVon !== -1 ? fgRows[r][cVon] : fgRows[r][3]);
            var dBis = normalizeGermanDateCellServer(cBis !== -1 ? fgRows[r][cBis] : fgRows[r][4]);
            if (!isMonatInGueltigkeitszeitraumServer(dVon, dBis, mNum, yNum)) {
              return jsonResponse({
                success: false,
                error: 'Der Monat ' + monatStr + ' liegt ganz oder teilweise in der Zukunft und außerhalb des Gültigkeitszeitraums (' + dVon + ' – ' + dBis + ').'
              });
            }
            break;
          }
        }
      }
    }
  }

  var existingMap = getMonatsabrechnungenByFahrgemeinschaftMap(ss);
  var currentList = existingMap[fgId] || [];
  var updatedList = currentList.filter(function(item) {
    return String(item.monat || '').trim() !== monatStr;
  });
  updatedList.push(abr);

  var now = new Date().toISOString();
  saveMonatsabrechnungenForFahrgemeinschaft(ss, fgId, updatedList, now);
  SpreadsheetApp.flush();

  return jsonResponse({
    success: true,
    monatsAbrechnungen: getMonatsabrechnungenByFahrgemeinschaftMap(ss)[fgId] || []
  });
}

/**
 * Löscht beim Entfernen einer Fahrgemeinschaft auch alle zugehörigen Zeilen
 * aus den Tabellenblättern 'Teilnehmer', 'Fahrstrecken' und 'Monatsabrechnungen'.
 */
function deleteTeilnehmerAndAbrechnungenForFahrgemeinschaft(ss, fgId) {
  if (!ss || !fgId) return;

  var sheetNames = [SHEET_TEILNEHMER, SHEET_FAHRSTRECKEN, SHEET_MONATSABRECHNUNGEN];
  for (var s = 0; s < sheetNames.length; s++) {
    var targetSheet = ss.getSheetByName(sheetNames[s]);
    if (!targetSheet) continue;
    var sData = targetSheet.getDataRange().getValues();
    if (sData.length <= 1) continue;
    var sHeaders = sData[0].map(function(h) { return String(h).trim().toLowerCase(); });
    var colFg = sHeaders.indexOf('fahrgemeinschaftid');
    if (colFg === -1) colFg = (sheetNames[s] === SHEET_FAHRSTRECKEN ? 2 : 1);
    for (var i = sData.length - 1; i >= 1; i--) {
      if (String(sData[i][colFg] || '').trim() === fgId) {
        targetSheet.deleteRow(i + 1);
      }
    }
  }
}

/**
 * Handler für die Berechnung der optimalen Route einer einzelnen Fahrgemeinschaft (oder eines Teilzeitraums).
 * Wenn persistOnServer === false übergeben wird, wird nur die Route berechnet ohne Legacy-Tabellen zu überschreiben.
 */
function handleCalculateFahrgemeinschaftRoute(currentUser, data) {
  var fahrer = data.fahrer || null;
  var mitfahrer = Array.isArray(data.mitfahrer) ? data.mitfahrer : [];
  var zielAdresse = String(data.zielAdresse || '').trim();
  var fgId = String(data.fahrgemeinschaftId || '').trim();
  var persistOnServer = data.persistOnServer !== false;

  var result = calculateOptimalRouteWithGoogleMaps(fahrer, mitfahrer, zielAdresse);

  // Nur bei explizitem Legacy-Aufruf ohne persistOnServer===false direkt in 'Fahrgemeinschaften' speichern
  if (fgId && persistOnServer) {
    try {
      initSheets();
      var ss = SpreadsheetApp.getActiveSpreadsheet();
      var sheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
      var rows = sheet.getDataRange().getValues();
      var headers = rows[0].map(function(h) { return String(h).trim().toLowerCase(); });
      var colGesamtKm = headers.indexOf('gesamtentfernungkm');
      var colGesamtMin = headers.indexOf('gesamtzeitdauerminuten');
      var colUpdated = headers.indexOf('updatedat');
      var now = new Date().toISOString();

      for (var i = 1; i < rows.length; i++) {
        if (String(rows[i][0]) === fgId) {
          var rowIdx1 = i + 1;
          if (colGesamtKm !== -1) sheet.getRange(rowIdx1, colGesamtKm + 1).setValue(result.gesamtEntfernungKm);
          if (colGesamtMin !== -1) sheet.getRange(rowIdx1, colGesamtMin + 1).setValue(result.gesamtZeitdauerMinuten);
          if (colUpdated !== -1) sheet.getRange(rowIdx1, colUpdated + 1).setValue(now);
          SpreadsheetApp.flush();
          break;
        }
      }
    } catch (_) {}
  }

  return jsonResponse({
    success: true,
    mitfahrerIds: result.mitfahrerIds,
    mitfahrerRouten: result.mitfahrerRouten,
    letzteEtappeArbeitsplatzKm: result.letzteEtappeArbeitsplatzKm || 0,
    letzteEtappeArbeitsplatzMinuten: result.letzteEtappeArbeitsplatzMinuten || 0,
    letzteEtappeArbeitsplatzSekunden: result.letzteEtappeArbeitsplatzSekunden || 0,
    gesamtEntfernungKm: result.gesamtEntfernungKm,
    gesamtZeitdauerMinuten: result.gesamtZeitdauerMinuten
  });
}

/**
 * Hilfsfunktion: Wählt die aktuell gültige (oder letzte) Fahrstrecke einer FG als Zusammenfassung aus.
 */
function pickActiveFahrstreckeServer(fahrstrecken) {
  if (!Array.isArray(fahrstrecken) || fahrstrecken.length === 0) return null;
  var today = new Date();
  var todayMid = new Date(today.getFullYear(), today.getMonth(), today.getDate()).getTime();
  for (var i = 0; i < fahrstrecken.length; i++) {
    var fs = fahrstrecken[i];
    var von = parseGermanOrIsoDateServer(fs.datumVon);
    var bis = parseGermanOrIsoDateServer(fs.datumBis);
    if ((!von || todayMid >= von.getTime()) && (!bis || todayMid <= bis.getTime())) {
      return fs;
    }
  }
  return fahrstrecken[fahrstrecken.length - 1];
}

/**
 * Alle Fahrgemeinschaften auslesen.
 * Verknüpft die Datensätze aus den Tabellenblättern:
 * - 'Fahrgemeinschaften'
 * - 'Teilnehmer' (inkl. datumVon/datumBis, Mehrfacheinträge, Fahrerwechsel)
 * - 'Fahrstrecken' (Option B: 1 Zeile pro Etappe, zeitlich abgegrenzt inkl. Grund)
 * - 'Monatsabrechnungen'
 * - 'PersonAdressen' (über personMap)
 * Synchronisiert fehlende/geänderte Fahrstreckenzeiträume selektiv (oder komplett bei forceRecalculate===true).
 */
function getAllFahrgemeinschaften(forceRecalculate) {
  initSheets();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
  if (!sheet) return [];
  var data = sheet.getDataRange().getValues();
  var list = [];
  if (data.length <= 1) return list;

  var headers = data[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var colId = headers.indexOf('id');
  var colCreatedById = headers.indexOf('createdbyuserid');
  var colCreatedByEmail = headers.indexOf('createdbyuseremail');
  var colVon = headers.indexOf('datumvon');
  var colBis = headers.indexOf('datumbis');
  var colFahrer = headers.indexOf('fahrerid');
  var colGesamtKm = headers.indexOf('gesamtentfernungkm');
  var colGesamtMin = headers.indexOf('gesamtzeitdauerminuten');
  var colUpdated = headers.indexOf('updatedat');

  var allPersons = getAllPersons();
  var personMap = {};
  for (var p = 0; p < allPersons.length; p++) {
    personMap[allPersons[p].id] = {
      id: allPersons[p].id,
      name: ((allPersons[p].vorname || '') + ' ' + (allPersons[p].name || '')).trim(),
      adresse: allPersons[p].adresse || '',
      arbeitsplatzAdresse: allPersons[p].arbeitsplatzAdresse || '',
      entfernungWohnortArbeitsplatz: Number(allPersons[p].entfernungWohnortArbeitsplatz) || 0,
      kostenProKm: Number(allPersons[p].kostenProKm) || 0,
      adressen: Array.isArray(allPersons[p].adressen) ? allPersons[p].adressen : []
    };
  }

  var teilnehmerByFg = getTeilnehmerByFahrgemeinschaftMap(ss);
  var fahrstreckenByFg = getFahrstreckenByFahrgemeinschaftMap(ss);
  var abrechnungenByFg = getMonatsabrechnungenByFahrgemeinschaftMap(ss);
  var anyUpdated = false;

  for (var i = 1; i < data.length; i++) {
    var row = data[i];
    var fgId = String((colId !== -1 ? row[colId] : row[0]) || '').trim();
    if (!fgId) continue;

    var datumVonVal = normalizeGermanDateCellServer(colVon !== -1 ? row[colVon] : row[3]);
    var datumBisVal = normalizeGermanDateCellServer(colBis !== -1 ? row[colBis] : row[4]);
    var fahrerId = String((colFahrer !== -1 ? row[colFahrer] : row[5]) || '').trim();

    var fgTeilnehmerData = teilnehmerByFg[fgId] || {
      teilnehmer: [],
      fahrerId: fahrerId,
      teilnehmerIds: fahrerId ? [fahrerId] : [],
      mitfahrerIds: [],
      mitfahrerRouten: []
    };

    if (!fahrerId && fgTeilnehmerData.fahrerId) {
      fahrerId = fgTeilnehmerData.fahrerId;
    }

    var teilnehmerIds = fgTeilnehmerData.teilnehmerIds.slice();
    if (fahrerId && teilnehmerIds.indexOf(fahrerId) === -1) {
      teilnehmerIds.unshift(fahrerId);
    }
    var mitfahrerIds = fgTeilnehmerData.mitfahrerIds.slice();
    if (mitfahrerIds.length === 0 && teilnehmerIds.length > 0) {
      mitfahrerIds = teilnehmerIds.filter(function(tid) { return tid !== fahrerId; });
    }
    var teilnehmerEntries = fgTeilnehmerData.teilnehmer.slice();

    // Falls für diese Fahrgemeinschaft noch kein Eintrag im Blatt 'Teilnehmer' existiert, initial anlegen
    if (teilnehmerEntries.length === 0 && fahrerId) {
      var initNow = String((colUpdated !== -1 ? row[colUpdated] : '') || new Date().toISOString());
      teilnehmerEntries = saveTeilnehmerForFahrgemeinschaft(
        ss, fgId, fahrerId, teilnehmerIds, [], personMap, initNow, null, datumVonVal, datumBisVal
      );
      anyUpdated = true;
    }

    // Zeitlich abgegrenzte Fahrstrecken aus dem Blatt 'Fahrstrecken' laden und selektiv synchronisieren
    var existingFs = fahrstreckenByFg[fgId] || [];
    var synced = syncFahrstreckenForFahrgemeinschaftServer(
      ss, fgId, datumVonVal, datumBisVal, teilnehmerEntries, existingFs, personMap, forceRecalculate === true
    );
    var fahrstrecken = synced.fahrstrecken;
    var activeFs = pickActiveFahrstreckeServer(fahrstrecken);

    var gesamtKm = activeFs ? (Number(activeFs.gesamtEntfernungKm) || 0) : (colGesamtKm !== -1 ? Number(row[colGesamtKm]) || 0 : 0);
    var gesamtMin = activeFs ? (Number(activeFs.gesamtZeitdauerMinuten) || 0) : (colGesamtMin !== -1 ? Number(row[colGesamtMin]) || 0 : 0);
    var mitfahrerRouten = activeFs && Array.isArray(activeFs.mitfahrerRouten) ? activeFs.mitfahrerRouten : [];
    if (activeFs && activeFs.fahrerId) {
      fahrerId = activeFs.fahrerId;
    }

    if (synced.anyChanged || (fahrstrecken.length > 0 && existingFs.length === 0)) {
      var nowFsUpdate = new Date().toISOString();
      saveFahrstreckenForFahrgemeinschaft(ss, fgId, fahrstrecken, personMap, nowFsUpdate);
      var row1 = i + 1;
      if (colGesamtKm !== -1) sheet.getRange(row1, colGesamtKm + 1).setValue(gesamtKm);
      if (colGesamtMin !== -1) sheet.getRange(row1, colGesamtMin + 1).setValue(gesamtMin);
      if (colUpdated !== -1) sheet.getRange(row1, colUpdated + 1).setValue(nowFsUpdate);
      anyUpdated = true;
    }

    var monatsAbrechnungen = abrechnungenByFg[fgId] || [];

    // Wenn Fahrstrecken sich geändert haben oder abgeschlossene Monate fehlen, Monatsabrechnungen aktualisieren
    if (fahrerId || fahrstrecken.length > 0) {
      var completedMonths = getAbgeschlosseneMonateImZeitraumServer(datumVonVal, datumBisVal);
      if (synced.anyChanged || forceRecalculate === true) {
        var monthsToRecalc = {};
        for (var cmr = 0; cmr < completedMonths.length; cmr++) {
          var keyC = ('0' + completedMonths[cmr].monatZahl).slice(-2) + '/' + completedMonths[cmr].jahr;
          monthsToRecalc[keyC] = completedMonths[cmr];
        }
        for (var exr = 0; exr < monatsAbrechnungen.length; exr++) {
          if (isMonatInGueltigkeitszeitraumServer(datumVonVal, datumBisVal, monatsAbrechnungen[exr].monatZahl, monatsAbrechnungen[exr].jahr)) {
            monthsToRecalc[monatsAbrechnungen[exr].monat] = {
              monatZahl: monatsAbrechnungen[exr].monatZahl,
              jahr: monatsAbrechnungen[exr].jahr
            };
          }
        }
        var recalculated = [];
        for (var mKey in monthsToRecalc) {
          if (!Object.prototype.hasOwnProperty.call(monthsToRecalc, mKey)) continue;
          recalculated.push(
            calculateServerMonatsAbrechnung(
              fgId, datumVonVal, datumBisVal, fahrerId, mitfahrerIds, mitfahrerRouten, gesamtKm,
              personMap, monthsToRecalc[mKey].monatZahl, monthsToRecalc[mKey].jahr, fahrstrecken
            )
          );
        }
        recalculated.sort(function(a, b) { return b.jahr !== a.jahr ? b.jahr - a.jahr : b.monatZahl - a.monatZahl; });
        monatsAbrechnungen = recalculated;
        saveMonatsabrechnungenForFahrgemeinschaft(ss, fgId, monatsAbrechnungen, new Date().toISOString());
        anyUpdated = true;
      } else {
        var existingMonthsMap = {};
        for (var em = 0; em < monatsAbrechnungen.length; em++) {
          existingMonthsMap[String(monatsAbrechnungen[em].monat || '').trim()] = true;
        }
        var addedAuto = false;
        for (var cm = 0; cm < completedMonths.length; cm++) {
          var cmObj = completedMonths[cm];
          var cmKey = ('0' + cmObj.monatZahl).slice(-2) + '/' + cmObj.jahr;
          if (!existingMonthsMap[cmKey]) {
            monatsAbrechnungen.push(
              calculateServerMonatsAbrechnung(
                fgId, datumVonVal, datumBisVal, fahrerId, mitfahrerIds, mitfahrerRouten, gesamtKm,
                personMap, cmObj.monatZahl, cmObj.jahr, fahrstrecken
              )
            );
            existingMonthsMap[cmKey] = true;
            addedAuto = true;
          }
        }
        if (addedAuto) {
          monatsAbrechnungen.sort(function(a, b) { return b.jahr !== a.jahr ? b.jahr - a.jahr : b.monatZahl - a.monatZahl; });
          saveMonatsabrechnungenForFahrgemeinschaft(ss, fgId, monatsAbrechnungen, new Date().toISOString());
          anyUpdated = true;
        }
      }
    }

    list.push({
      id: fgId,
      createdByUserId: String((colCreatedById !== -1 ? row[colCreatedById] : row[1]) || ''),
      createdByUserEmail: String((colCreatedByEmail !== -1 ? row[colCreatedByEmail] : row[2]) || ''),
      datumVon: datumVonVal,
      datumBis: datumBisVal,
      fahrerId: fahrerId,
      teilnehmer: teilnehmerEntries,
      teilnehmerIds: teilnehmerIds,
      mitfahrerIds: mitfahrerIds,
      mitfahrerRouten: mitfahrerRouten,
      fahrstrecken: fahrstrecken,
      gesamtEntfernungKm: gesamtKm > 0 ? gesamtKm : null,
      gesamtZeitdauerMinuten: gesamtMin > 0 ? gesamtMin : null,
      monatsAbrechnungen: monatsAbrechnungen,
      updatedAt: String((colUpdated !== -1 ? row[colUpdated] : row[row.length - 1]) || '')
    });
  }

  if (anyUpdated) {
    SpreadsheetApp.flush();
  }
  return list;
}

/**
 * Neue Fahrgemeinschaft anlegen.
 * Schreibt die Stammdaten in 'Fahrgemeinschaften', alle zeitlich abgegrenzten Teilnehmer in 'Teilnehmer',
 * alle optimalen Fahrstreckenzeiträume (Option B) in 'Fahrstrecken'
 * und alle Monatsabrechnungen in 'Monatsabrechnungen'.
 */
function handleCreateFahrgemeinschaft(currentUser, data) {
  initSheets();
  var datumVon = normalizeGermanDateCellServer((data.datumVon || '').trim());
  var datumBis = normalizeGermanDateCellServer((data.datumBis || '').trim());
  var explicitTeilnehmer = Array.isArray(data.teilnehmer) && data.teilnehmer.length > 0 ? data.teilnehmer : null;
  var explicitFahrstrecken = Array.isArray(data.fahrstrecken) ? data.fahrstrecken : [];

  var fahrerId = String(data.fahrerId || '').trim();
  var teilnehmerIds = Array.isArray(data.teilnehmerIds) ? data.teilnehmerIds.slice() : String(data.teilnehmerIds || '').split(',').filter(Boolean);

  if (explicitTeilnehmer) {
    for (var et = 0; et < explicitTeilnehmer.length; et++) {
      var ePid = String(explicitTeilnehmer[et].personId || '').trim();
      if (!ePid) continue;
      if (teilnehmerIds.indexOf(ePid) === -1) teilnehmerIds.push(ePid);
      if (!fahrerId && String(explicitTeilnehmer[et].rolle || '').toLowerCase() === 'fahrer') {
        fahrerId = ePid;
      }
    }
  }
  if (fahrerId && teilnehmerIds.indexOf(fahrerId) === -1) {
    teilnehmerIds.unshift(fahrerId);
  }
  var mitfahrerIds = teilnehmerIds.filter(function(id) { return id !== fahrerId; });
  var monatsAbrechnungen = Array.isArray(data.monatsAbrechnungen) ? data.monatsAbrechnungen : [];

  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var personMap = readPersonMapRaw(ss);
  var id = 'fg_' + Utilities.getUuid();
  var now = new Date().toISOString();

  // 1. Teilnehmer in eigenes Tabellenblatt 'Teilnehmer' speichern
  var savedTeilnehmer = saveTeilnehmerForFahrgemeinschaft(
    ss, id, fahrerId, teilnehmerIds, [], personMap, now, explicitTeilnehmer, datumVon, datumBis
  );

  // 2. Fahrstreckenzeiträume selektiv erzeugen/berechnen und im Blatt 'Fahrstrecken' (Option B) speichern
  var synced = syncFahrstreckenForFahrgemeinschaftServer(
    ss, id, datumVon, datumBis, savedTeilnehmer, explicitFahrstrecken, personMap, false
  );
  var finalFahrstrecken = synced.fahrstrecken;
  saveFahrstreckenForFahrgemeinschaft(ss, id, finalFahrstrecken, personMap, now);

  var activeFs = pickActiveFahrstreckeServer(finalFahrstrecken);
  var mitfahrerRouten = activeFs && Array.isArray(activeFs.mitfahrerRouten) ? activeFs.mitfahrerRouten : (Array.isArray(data.mitfahrerRouten) ? data.mitfahrerRouten : []);
  var gesamtEntfernungKm = activeFs ? (Number(activeFs.gesamtEntfernungKm) || 0) : (Number(data.gesamtEntfernungKm) || 0);
  var gesamtZeitdauerMinuten = activeFs ? (Number(activeFs.gesamtZeitdauerMinuten) || 0) : (Number(data.gesamtZeitdauerMinuten) || 0);
  if (activeFs && activeFs.fahrerId) fahrerId = activeFs.fahrerId;

  // 3. In Tabellenblatt 'Fahrgemeinschaften' speichern
  var sheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
  var headers = sheet.getRange(1, 1, 1, sheet.getLastColumn()).getValues()[0].map(function(h) { return String(h).trim().toLowerCase(); });
  var rowVals = new Array(headers.length);
  for (var c = 0; c < headers.length; c++) {
    var h = headers[c];
    if (h === 'id') rowVals[c] = id;
    else if (h === 'createdbyuserid') rowVals[c] = currentUser.userId || currentUser.id || '';
    else if (h === 'createdbyuseremail') rowVals[c] = currentUser.email || '';
    else if (h === 'datumvon') rowVals[c] = datumVon;
    else if (h === 'datumbis') rowVals[c] = datumBis;
    else if (h === 'fahrerid') rowVals[c] = fahrerId;
    else if (h === 'gesamtentfernungkm') rowVals[c] = gesamtEntfernungKm;
    else if (h === 'gesamtzeitdauerminuten') rowVals[c] = gesamtZeitdauerMinuten;
    else if (h === 'updatedat') rowVals[c] = now;
    else rowVals[c] = '';
  }
  var nextFgRow = sheet.getLastRow() + 1;
  var colFgVon = headers.indexOf('datumvon');
  var colFgBis = headers.indexOf('datumbis');
  if (colFgVon !== -1) sheet.getRange(nextFgRow, colFgVon + 1).setNumberFormat('@');
  if (colFgBis !== -1) sheet.getRange(nextFgRow, colFgBis + 1).setNumberFormat('@');
  sheet.getRange(nextFgRow, 1, 1, rowVals.length).setValues([rowVals]);

  // 4. Monatsabrechnungen in eigenes Tabellenblatt 'Monatsabrechnungen' speichern
  if (monatsAbrechnungen.length === 0 && (fahrerId || finalFahrstrecken.length > 0)) {
    var completedCreate = getAbgeschlosseneMonateImZeitraumServer(datumVon, datumBis);
    for (var cc = 0; cc < completedCreate.length; cc++) {
      monatsAbrechnungen.push(
        calculateServerMonatsAbrechnung(
          id, datumVon, datumBis, fahrerId, mitfahrerIds, mitfahrerRouten, gesamtEntfernungKm,
          personMap, completedCreate[cc].monatZahl, completedCreate[cc].jahr, finalFahrstrecken
        )
      );
    }
    monatsAbrechnungen.sort(function(a, b) { return b.jahr !== a.jahr ? b.jahr - a.jahr : b.monatZahl - a.monatZahl; });
  }
  if (monatsAbrechnungen.length > 0) {
    saveMonatsabrechnungenForFahrgemeinschaft(ss, id, monatsAbrechnungen, now);
  }
  SpreadsheetApp.flush();

  var created = {
    id: id,
    createdByUserId: currentUser.userId || currentUser.id || '',
    createdByUserEmail: currentUser.email || '',
    datumVon: datumVon,
    datumBis: datumBis,
    fahrerId: fahrerId,
    teilnehmer: savedTeilnehmer,
    teilnehmerIds: teilnehmerIds,
    mitfahrerIds: mitfahrerIds,
    mitfahrerRouten: mitfahrerRouten,
    fahrstrecken: finalFahrstrecken,
    gesamtEntfernungKm: gesamtEntfernungKm > 0 ? gesamtEntfernungKm : null,
    gesamtZeitdauerMinuten: gesamtZeitdauerMinuten > 0 ? gesamtZeitdauerMinuten : null,
    monatsAbrechnungen: monatsAbrechnungen,
    updatedAt: now
  };

  return jsonResponse({
    success: true,
    fahrgemeinschaft: created
  });
}

/**
 * Bestehende Fahrgemeinschaft aktualisieren.
 * Aktualisiert 'Fahrgemeinschaften', 'Teilnehmer', selektiv 'Fahrstrecken' (Option B)
 * sowie 'Monatsabrechnungen'.
 */
function handleUpdateFahrgemeinschaft(currentUser, data) {
  initSheets();
  var id = String(data.id || '').trim();
  var datumVon = normalizeGermanDateCellServer((data.datumVon || '').trim());
  var datumBis = normalizeGermanDateCellServer((data.datumBis || '').trim());
  var explicitTeilnehmer = Array.isArray(data.teilnehmer) && data.teilnehmer.length > 0 ? data.teilnehmer : null;
  var explicitFahrstrecken = Array.isArray(data.fahrstrecken) ? data.fahrstrecken : null;

  var fahrerId = String(data.fahrerId || '').trim();
  var teilnehmerIds = Array.isArray(data.teilnehmerIds) ? data.teilnehmerIds.slice() : String(data.teilnehmerIds || '').split(',').filter(Boolean);
  if (explicitTeilnehmer) {
    for (var et = 0; et < explicitTeilnehmer.length; et++) {
      var ePid = String(explicitTeilnehmer[et].personId || '').trim();
      if (!ePid) continue;
      if (teilnehmerIds.indexOf(ePid) === -1) teilnehmerIds.push(ePid);
      if (!fahrerId && String(explicitTeilnehmer[et].rolle || '').toLowerCase() === 'fahrer') {
        fahrerId = ePid;
      }
    }
  }
  if (fahrerId && teilnehmerIds.indexOf(fahrerId) === -1) {
    teilnehmerIds.unshift(fahrerId);
  }
  var mitfahrerIds = teilnehmerIds.filter(function(tid) { return tid !== fahrerId; });
  var monatsAbrechnungen = Array.isArray(data.monatsAbrechnungen) ? data.monatsAbrechnungen : null;

  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
  var rows = sheet.getDataRange().getValues();
  var foundRow = -1;
  for (var i = 1; i < rows.length; i++) {
    if (String(rows[i][0]) === id) {
      foundRow = i + 1;
      break;
    }
  }

  if (foundRow === -1) {
    return jsonResponse({ success: false, error: 'Fahrgemeinschaft nicht gefunden.' });
  }

  var personMap = readPersonMapRaw(ss);
  var now = new Date().toISOString();

  // 1. Teilnehmer im Tabellenblatt 'Teilnehmer' aktualisieren
  var savedTeilnehmer = saveTeilnehmerForFahrgemeinschaft(
    ss, id, fahrerId, teilnehmerIds, [], personMap, now, explicitTeilnehmer, datumVon, datumBis
  );

  // 2. Fahrstreckenzeiträume selektiv aktualisieren (nur betroffene Zeiträume werden neu ermittelt)
  var existingFs = getFahrstreckenByFahrgemeinschaftMap(ss)[id] || [];
  var seedFs = (explicitFahrstrecken && explicitFahrstrecken.length > 0)
    ? explicitFahrstrecken.concat(existingFs)
    : existingFs;
  var synced = syncFahrstreckenForFahrgemeinschaftServer(
    ss, id, datumVon, datumBis, savedTeilnehmer, seedFs, personMap, false
  );
  var finalFahrstrecken = synced.fahrstrecken;
  saveFahrstreckenForFahrgemeinschaft(ss, id, finalFahrstrecken, personMap, now);

  var activeFs = pickActiveFahrstreckeServer(finalFahrstrecken);
  var mitfahrerRouten = activeFs && Array.isArray(activeFs.mitfahrerRouten) ? activeFs.mitfahrerRouten : (Array.isArray(data.mitfahrerRouten) ? data.mitfahrerRouten : []);
  var gesamtEntfernungKm = activeFs ? (Number(activeFs.gesamtEntfernungKm) || 0) : (Number(data.gesamtEntfernungKm) || 0);
  var gesamtZeitdauerMinuten = activeFs ? (Number(activeFs.gesamtZeitdauerMinuten) || 0) : (Number(data.gesamtZeitdauerMinuten) || 0);
  if (activeFs && activeFs.fahrerId) fahrerId = activeFs.fahrerId;

  // 3. Stammdaten in 'Fahrgemeinschaften' aktualisieren
  var headers = rows[0].map(function(h) { return String(h).trim().toLowerCase(); });
  for (var c = 0; c < headers.length; c++) {
    var h = headers[c];
    var col1 = c + 1;
    if (h === 'datumvon') {
      sheet.getRange(foundRow, col1).setNumberFormat('@').setValue(datumVon);
    } else if (h === 'datumbis') {
      sheet.getRange(foundRow, col1).setNumberFormat('@').setValue(datumBis);
    } else if (h === 'fahrerid') sheet.getRange(foundRow, col1).setValue(fahrerId);
    else if (h === 'gesamtentfernungkm') sheet.getRange(foundRow, col1).setValue(gesamtEntfernungKm);
    else if (h === 'gesamtzeitdauerminuten') sheet.getRange(foundRow, col1).setValue(gesamtZeitdauerMinuten);
    else if (h === 'updatedat') sheet.getRange(foundRow, col1).setValue(now);
  }

  // 4. Monatsabrechnungen im Tabellenblatt 'Monatsabrechnungen' aktualisieren / neu berechnen
  if (monatsAbrechnungen !== null) {
    saveMonatsabrechnungenForFahrgemeinschaft(ss, id, monatsAbrechnungen, now);
  } else {
    var existingAbr = getMonatsabrechnungenByFahrgemeinschaftMap(ss)[id] || [];
    if (synced.anyChanged || existingAbr.length === 0) {
      var monthsMap = {};
      var completedUpd = getAbgeschlosseneMonateImZeitraumServer(datumVon, datumBis);
      for (var cu = 0; cu < completedUpd.length; cu++) {
        monthsMap[('0' + completedUpd[cu].monatZahl).slice(-2) + '/' + completedUpd[cu].jahr] = completedUpd[cu];
      }
      for (var ea = 0; ea < existingAbr.length; ea++) {
        if (isMonatInGueltigkeitszeitraumServer(datumVon, datumBis, existingAbr[ea].monatZahl, existingAbr[ea].jahr)) {
          monthsMap[existingAbr[ea].monat] = { monatZahl: existingAbr[ea].monatZahl, jahr: existingAbr[ea].jahr };
        }
      }
      var recalcUpd = [];
      for (var mk in monthsMap) {
        if (!Object.prototype.hasOwnProperty.call(monthsMap, mk)) continue;
        recalcUpd.push(
          calculateServerMonatsAbrechnung(
            id, datumVon, datumBis, fahrerId, mitfahrerIds, mitfahrerRouten, gesamtEntfernungKm,
            personMap, monthsMap[mk].monatZahl, monthsMap[mk].jahr, finalFahrstrecken
          )
        );
      }
      recalcUpd.sort(function(a, b) { return b.jahr !== a.jahr ? b.jahr - a.jahr : b.monatZahl - a.monatZahl; });
      monatsAbrechnungen = recalcUpd;
      saveMonatsabrechnungenForFahrgemeinschaft(ss, id, monatsAbrechnungen, now);
    } else {
      monatsAbrechnungen = existingAbr;
    }
  }

  SpreadsheetApp.flush();

  return jsonResponse({
    success: true,
    fahrgemeinschaft: {
      id: id,
      createdByUserId: currentUser.userId || currentUser.id || '',
      createdByUserEmail: currentUser.email || '',
      datumVon: datumVon,
      datumBis: datumBis,
      fahrerId: fahrerId,
      teilnehmer: savedTeilnehmer,
      teilnehmerIds: teilnehmerIds,
      mitfahrerIds: mitfahrerIds,
      mitfahrerRouten: mitfahrerRouten,
      fahrstrecken: finalFahrstrecken,
      gesamtEntfernungKm: gesamtEntfernungKm > 0 ? gesamtEntfernungKm : null,
      gesamtZeitdauerMinuten: gesamtZeitdauerMinuten > 0 ? gesamtZeitdauerMinuten : null,
      monatsAbrechnungen: monatsAbrechnungen || [],
      updatedAt: now
    }
  });
}

/**
 * Fahrgemeinschaft löschen (inkl. zugehöriger Einträge in 'Teilnehmer' und 'Monatsabrechnungen')
 */
function handleDeleteFahrgemeinschaft(currentUser, data) {
  initSheets();
  var id = (data.id || '').trim();
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sheet = ss.getSheetByName(SHEET_FAHRGEMEINSCHAFTEN);
  if (sheet) {
    var rows = sheet.getDataRange().getValues();
    for (var i = 1; i < rows.length; i++) {
      if (String(rows[i][0]) === id) {
        sheet.deleteRow(i + 1);
        break;
      }
    }
  }
  deleteTeilnehmerAndAbrechnungenForFahrgemeinschaft(ss, id);
  SpreadsheetApp.flush();
  return jsonResponse({ success: true });
}
