// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

const List<String> _geminiModels = <String>[
  'gemini-3.1-flash-lite',
  'gemini-flash-lite-latest',
  'gemini-flash-latest',
];

String _runGit(List<String> args, {String fallback = ''}) {
  try {
    final ProcessResult res = Process.runSync(
      'git',
      args,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    if (res.exitCode != 0) {
      return fallback;
    }
    return (res.stdout as String).trim();
  } catch (_) {
    return fallback;
  }
}

bool _refExists(String ref) {
  if (ref.isEmpty) {
    return false;
  }
  try {
    final ProcessResult res = Process.runSync('git', <String>[
      'cat-file',
      '-e',
      '$ref^{commit}',
    ]);
    return res.exitCode == 0;
  } catch (_) {
    return false;
  }
}

String _twoDigits(int n) => n.toString().padLeft(2, '0');

Map<String, String> _formatNowDe() {
  final DateTime now = DateTime.now().toLocal();
  final String date =
      '${_twoDigits(now.day)}.${_twoDigits(now.month)}.${now.year}';
  final String time = '${_twoDigits(now.hour)}:${_twoDigits(now.minute)}';
  return <String, String>{'date': date, 'time': time};
}

Future<String?> _callGemini({
  required String prompt,
  required String apiKey,
  required bool useAi,
}) async {
  if (!useAi || apiKey.isEmpty) {
    print(
      'ℹ️ KI-Generierung übersprungen (deaktiviert oder kein GEMINI_API_KEY gesetzt).',
    );
    return null;
  }

  for (final String model in _geminiModels) {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      print('🤖 Anfrage an Gemini-Modell: $model ...');
      final Uri uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
      );
      final HttpClientRequest req = await client
          .postUrl(uri)
          .timeout(const Duration(seconds: 35));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
      req.headers.set('x-goog-api-key', apiKey);

      final String payload = jsonEncode(<String, Object>{
        'contents': <Object>[
          <String, Object>{
            'parts': <Object>[
              <String, String>{'text': prompt},
            ],
          },
        ],
        'generationConfig': <String, Object>{
          'temperature': 0.3,
          'maxOutputTokens': 1500,
        },
      });
      req.add(utf8.encode(payload));

      final HttpClientResponse res = await req
          .close()
          .timeout(const Duration(seconds: 35));
      final String body = await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 20));

      if (res.statusCode != 200) {
        print(
          '⚠️ Modell $model antwortete mit HTTP ${res.statusCode}. Probiere Fallback...',
        );
        continue;
      }

      final Object? decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final List<dynamic>? candidates =
            decoded['candidates'] as List<dynamic>?;
        if (candidates != null && candidates.isNotEmpty) {
          final Map<String, dynamic>? content =
              (candidates.first as Map<String, dynamic>)['content']
                  as Map<String, dynamic>?;
          final List<dynamic>? parts = content?['parts'] as List<dynamic>?;
          if (parts != null) {
            final String text = parts
                .map((dynamic p) =>
                    (p as Map<String, dynamic>)['text'] as String? ?? '')
                .join()
                .trim();
            if (text.isNotEmpty) {
              print('✅ Antwort von $model erfolgreich erhalten.');
              return text;
            }
          }
        }
      }
    } catch (e) {
      print('⚠️ Fehler bei Modell $model: $e');
    } finally {
      client.close(force: true);
    }
  }

  print('⚠️ Alle Gemini-Modelle nicht erreichbar – nutze Git-Fallback.');
  return null;
}

String _buildFallbackReleaseNotes({
  required bool isInitialRelease,
  required String commitList,
  required String fullVersion,
}) {
  if (isInitialRelease) {
    return <String>[
      '### ✨ Highlights zum Start',
      '',
      '- **Benutzer- & Personenverwaltung:** Sichere Anmeldung sowie Profildaten mit Wohn-/Arbeitsadresse, Adresshistorie und Kfz-Daten.',
      '- **Fahrgemeinschaften & Routenplanung:** Flexible Fahrer-/Mitfahrer-Zeiträume mit automatischer Entfernungs- und Reihenfolgeberechnung.',
      '- **Automatische Monatsabrechnung:** Faire Kostenaufteilung nach Werktagen (Mo–Fr ohne Feiertage) inklusive untermonatiger Wechsel.',
      '- **Multi-Plattform & Backend:** Fertige Pakete für Android, iOS, Windows, macOS, Linux und Web – inklusive Demo-Modus und Google Apps Script Backend.',
    ].join('\n');
  }

  if (commitList.isNotEmpty) {
    return '### 🔧 Änderungen in dieser Version\n\n$commitList';
  }
  return '### 🔧 Änderungen in dieser Version\n\n- Wartungs- und Stabilitätsverbesserungen für Version `$fullVersion`.';
}

Future<void> main() async {
  final Map<String, String> env = Platform.environment;
  final String semver = (env['SEMVER'] ?? '1.0.0').trim();
  final String buildNumber = (env['BUILD_NUMBER'] ?? '1').trim();
  final String fullVersion =
      (env['FULL_VERSION'] ?? '$semver+$buildNumber').trim();
  final String tag = (env['TAG'] ?? 'v$semver').trim();
  final String releaseMode = (env['RELEASE_MODE'] ?? 'new_release').trim();
  final String prevTag = (env['PREV_TAG'] ?? '').trim();
  final String commitSha =
      (env['COMMIT_SHA'] ?? _runGit(<String>['rev-parse', 'HEAD'])).trim();
  final bool useAi = (env['USE_AI'] ?? 'true').toLowerCase() != 'false';
  final String geminiApiKey = (env['GEMINI_API_KEY'] ?? '').trim();

  final Directory metadataDir = Directory('metadata')..createSync(recursive: true);

  final File installFile = File('.github/templates/INSTALLATION.md');
  final String installSection = installFile.existsSync()
      ? installFile.readAsStringSync().trim()
      : '### 📦 Downloads & Installation\n\nLade das passende Paket für dein Betriebssystem direkt unten unter **Assets** herunter.';

  final File existingBodyFile = File('metadata/existing_release_body.md');
  final String existingBody = existingBodyFile.existsSync()
      ? existingBodyFile.readAsStringSync()
      : '';

  String baseRef = '';
  bool isInitialRelease = false;

  if (releaseMode == 'update_release') {
    final RegExp metaRegex = RegExp(
      r'<!--\s*release-meta:\s*commit=([0-9a-f]{7,40})',
      caseSensitive: false,
    );
    final RegExpMatch? match = metaRegex.firstMatch(existingBody);
    if (match != null && _refExists(match.group(1)!)) {
      baseRef = match.group(1)!;
    } else if (_refExists(tag)) {
      baseRef = tag;
    } else if (_refExists('HEAD~1')) {
      baseRef = 'HEAD~1';
    }
  } else {
    if (prevTag.isNotEmpty && _refExists(prevTag)) {
      baseRef = prevTag;
    } else {
      isInitialRelease = true;
    }
  }

  String commitList = '';
  List<String> changedFiles = <String>[];
  String codeDiff = '';

  const Set<String> ignoredFiles = <String>{
    'CHANGELOG.md',
    'README.md',
  };

  final String headSha = _runGit(<String>['rev-parse', 'HEAD']);
  if (!isInitialRelease &&
      baseRef.isNotEmpty &&
      _runGit(<String>['rev-parse', baseRef]) != headSha) {
    commitList = _runGit(<String>[
      'log',
      '$baseRef..HEAD',
      '--no-merges',
      '--pretty=format:- %s (%h)',
    ]);
    final String rawFiles = _runGit(<String>[
      'diff',
      '$baseRef..HEAD',
      '--name-only',
    ]);
    changedFiles = rawFiles
        .split(RegExp(r'\r?\n'))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty && !ignoredFiles.contains(s))
        .toList();

    codeDiff = _runGit(<String>[
      'diff',
      '$baseRef..HEAD',
      '--',
      '.',
      ':(exclude)pubspec.lock',
      ':(exclude)*.png',
      ':(exclude)*.ico',
    ]);
  } else {
    commitList = _runGit(<String>[
      'log',
      '-n',
      '15',
      '--no-merges',
      '--pretty=format:- %s (%h)',
    ]);
  }

  if (codeDiff.length > 35000) {
    codeDiff = '${codeDiff.substring(0, 35000)}\n\n... (Diff gekürzt)';
  }

  final Map<String, String> now = _formatNowDe();
  final String date = now['date']!;
  final String time = now['time']!;
  final String metaComment =
      '<!-- release-meta: commit=$commitSha build=$buildNumber semver=$semver -->';
  final String releaseHeading = '## 🚀 Mitfahren v$semver (Build $buildNumber)';

  if (releaseMode == 'new_release') {
    final File readmeFile = File('README.md');
    final String readmeRaw =
        readmeFile.existsSync() ? readmeFile.readAsStringSync() : '';
    final String readmeExcerpt = readmeRaw.length > 4000
        ? readmeRaw.substring(0, 4000)
        : readmeRaw;

    final String prompt = isInitialRelease
        ? <String>[
            'Du bist Release-Manager für die Open-Source-Flutter-App "Mitfahren" (Fahrgemeinschafts-, Personen- und Monatsabrechnungs-Verwaltung).',
            'Wir veröffentlichen das erste offizielle Multi-Plattform-Release v$semver (Build $buildNumber) für Android, iOS, Windows, macOS, Linux und Web.',
            '',
            'Erstelle professionelle deutsche Release-Texte und trenne die beiden Teile exakt mit ---SPLIT--- (schreibe NICHT die Wörter TEIL 1 oder TEIL 2!):',
            '',
            'Vor ---SPLIT--- (für die GitHub-Release-Seite & CHANGELOG):',
            '- Starte direkt mit "### ✨ Highlights" (keine H1/H2-Überschrift verwenden!).',
            '- Fasse die Kernfunktionen übersichtlich mit passenden Emojis und Aufzählungspunkten zusammen.',
            '- Halte dich strikt an die Projektbeschreibung und erfinde keine Funktionen.',
            '',
            '---SPLIT---',
            '',
            'Nach ---SPLIT--- (Kurzfassung für die README, maximal 2-3 Sätze):',
            '- Knackige deutsche Zusammenfassung dieses Releases ohne Überschrift.',
            '',
            'Projektbeschreibung (README):',
            readmeExcerpt,
          ].join('\n')
        : <String>[
            'Du bist Release-Manager für die Flutter-App "Mitfahren".',
            'Wir veröffentlichen die neue Version v$semver (Build $buildNumber), Änderungen seit $prevTag.',
            '',
            'Erstelle professionelle deutsche Release-Texte und trenne die beiden Teile exakt mit ---SPLIT--- (schreibe NICHT TEIL 1 oder TEIL 2!):',
            '',
            'Vor ---SPLIT--- (für GitHub Release & CHANGELOG):',
            '- Starte mit H3-Abschnitten wie "### ✨ Neuerungen" oder "### 🐛 Fehlerbehebungen & Verbesserungen" (keine H1/H2!).',
            '- Erkläre verständlich den Nutzen der Änderungen.',
            '',
            '---SPLIT---',
            '',
            'Nach ---SPLIT--- (Kurzfassung für die README, maximal 2-3 Sätze):',
            '- Knackige deutsche Zusammenfassung dieses Releases ohne Überschrift.',
            '',
            'Commits:',
            commitList.isEmpty ? '(keine Commit-Liste)' : commitList,
            '',
            'Geänderte Dateien:',
            changedFiles.isEmpty ? '(keine Dateiliste)' : changedFiles.join('\n'),
            '',
            'Code-Diff:',
            codeDiff.isEmpty ? '(kein Diff verfügbar)' : codeDiff,
          ].join('\n');

    final String? aiResponse = await _callGemini(
      prompt: prompt,
      apiKey: geminiApiKey,
      useAi: useAi,
    );

    String releaseNotes = '';
    String readmeSummary = '';
    if (aiResponse != null) {
      final List<String> parts = aiResponse.split('---SPLIT---');
      releaseNotes = parts.first
          .replaceFirst(RegExp(r'^TEIL\s*1[^\n]*\n?', caseSensitive: false), '')
          .trim();
      if (parts.length > 1) {
        readmeSummary = parts[1]
            .replaceFirst(RegExp(r'^TEIL\s*2[^\n]*\n?', caseSensitive: false), '')
            .trim();
      }
    }

    if (releaseNotes.isEmpty) {
      releaseNotes = _buildFallbackReleaseNotes(
        isInitialRelease: isInitialRelease,
        commitList: commitList,
        fullVersion: fullVersion,
      );
    }
    if (readmeSummary.isEmpty) {
      readmeSummary = isInitialRelease
          ? 'Erstveröffentlichung von **Mitfahren v$semver** mit fertigen Paketen für Android, iOS, Windows, macOS, Linux und Web.'
          : 'Release **v$semver** (Build +$buildNumber) mit aktuellen Verbesserungen und aktualisierten Paketen für alle Plattformen.';
    }

    if (!isInitialRelease &&
        changedFiles.isNotEmpty &&
        changedFiles.length <= 25) {
      final String fileBullets =
          changedFiles.map((String f) => '- `$f`').join('\n');
      releaseNotes +=
          '\n\n<details>\n<summary>📂 Geänderte Dateien (${changedFiles.length})</summary>\n\n$fileBullets\n</details>';
    }

    final String releaseBody = <String>[
      metaComment,
      releaseHeading,
      '',
      releaseNotes,
      '',
      '<!-- BUILD_UPDATES_START -->',
      '<!-- BUILD_UPDATES_END -->',
      '',
      '---',
      '',
      installSection,
      '',
    ].join('\n');

    final String readmeBlock = <String>[
      '**Version `v$semver` (Build `+$buildNumber` – Stand: $date)**',
      '',
      readmeSummary,
    ].join('\n');

    final String changelogEntry = <String>[
      '## [v$semver] - $date (Build +$buildNumber)',
      '',
      releaseNotes,
      '',
      '---',
      '',
    ].join('\n');

    File('${metadataDir.path}/release_body.md').writeAsStringSync(releaseBody);
    File('${metadataDir.path}/readme_summary.md').writeAsStringSync(readmeBlock);
    File('${metadataDir.path}/changelog_entry.md')
        .writeAsStringSync(changelogEntry);
    print('✅ Neue Release-Texte für v$semver (Build +$buildNumber) erstellt.');
    return;
  }

  // --- update_release: gleiches SemVer (z.B. 1.0.0+1 -> 1.0.0+2) ---
  final String prompt = <String>[
    'Du bist Release-Manager für die Flutter-App "Mitfahren".',
    'Für das bestehende Release v$semver wurde ein neues Build +$buildNumber ($fullVersion) gebaut.',
    'Fasse die Änderungen seit dem letzten Build in 1 bis maximal 3 prägnanten deutschen Stichpunkten zusammen.',
    'Beginne jeden Punkt direkt mit `- 🐛 Fix:`, `- ✨ Neu:` oder `- 🔧 Verbesserung:`. Keine Einleitung, keine Überschrift!',
    '',
    'Commits:',
    commitList.isEmpty ? '(keine Commit-Liste)' : commitList,
    '',
    'Geänderte Dateien:',
    changedFiles.isEmpty ? '(keine Dateiliste)' : changedFiles.join('\n'),
    '',
    'Code-Diff:',
    codeDiff.isEmpty ? '(kein Diff verfügbar)' : codeDiff,
  ].join('\n');

  String? patchPoints = await _callGemini(
    prompt: prompt,
    apiKey: geminiApiKey,
    useAi: useAi,
  );
  if (patchPoints == null || patchPoints.isEmpty) {
    patchPoints = commitList.isNotEmpty
        ? commitList
        : '- 🔧 Aktualisierte Release-Pakete für Build `+$buildNumber`.';
  }

  final String filesLine =
      changedFiles.isNotEmpty && changedFiles.length <= 15
          ? '\n- 📂 Geänderte Dateien: ${changedFiles.map((String f) => '`$f`').join(', ')}'
          : '';

  final String newUpdateEntry =
      '#### Build +$buildNumber ($date, $time Uhr)\n${patchPoints.trim()}$filesLine';

  String updatedBody = existingBody;
  const String startMarker = '<!-- BUILD_UPDATES_START -->';
  const String endMarker = '<!-- BUILD_UPDATES_END -->';
  final String sectionHeader = '### 🩹 Build-Updates für v$semver';

  if (updatedBody.trim().isEmpty) {
    updatedBody = <String>[
      metaComment,
      releaseHeading,
      '',
      _buildFallbackReleaseNotes(
        isInitialRelease: false,
        commitList: commitList,
        fullVersion: fullVersion,
      ),
      '',
      startMarker,
      sectionHeader,
      '',
      newUpdateEntry,
      endMarker,
      '',
      '---',
      '',
      installSection,
      '',
    ].join('\n');
  } else {
    final RegExp metaTagRegex = RegExp(
      r'<!--\s*release-meta:.*?-->',
      caseSensitive: false,
    );
    if (metaTagRegex.hasMatch(updatedBody)) {
      updatedBody = updatedBody.replaceFirst(metaTagRegex, metaComment);
    } else {
      updatedBody = '$metaComment\n$updatedBody';
    }

    final RegExp headingRegex = RegExp(
      r'^## 🚀 Mitfahren v[^\n]+$',
      multiLine: true,
    );
    if (headingRegex.hasMatch(updatedBody)) {
      updatedBody = updatedBody.replaceFirst(headingRegex, releaseHeading);
    }

    final int startIdx = updatedBody.indexOf(startMarker);
    final int endIdx = updatedBody.indexOf(endMarker);

    if (startIdx != -1 && endIdx != -1 && endIdx > startIdx) {
      String inner =
          updatedBody.substring(startIdx + startMarker.length, endIdx).trim();
      inner = inner
          .replaceFirst(
            RegExp(r'^### 🩹 Build-Updates[^\n]*\n*', caseSensitive: false),
            '',
          )
          .trim();

      final String combined = inner.isNotEmpty
          ? '$sectionHeader\n\n$newUpdateEntry\n\n$inner'
          : '$sectionHeader\n\n$newUpdateEntry';

      updatedBody =
          '${updatedBody.substring(0, startIdx)}$startMarker\n$combined\n$endMarker${updatedBody.substring(endIdx + endMarker.length)}';
    } else {
      final String block =
          '\n\n$startMarker\n$sectionHeader\n\n$newUpdateEntry\n$endMarker\n';
      final int dividerIdx = updatedBody.lastIndexOf('\n---');
      if (dividerIdx != -1) {
        updatedBody =
            '${updatedBody.substring(0, dividerIdx)}$block${updatedBody.substring(dividerIdx)}';
      } else {
        updatedBody += block;
      }
    }
  }

  File('${metadataDir.path}/release_body.md').writeAsStringSync(updatedBody);
  File('${metadataDir.path}/readme_summary.md').writeAsStringSync('');
  File('${metadataDir.path}/changelog_entry.md').writeAsStringSync('');
  print(
    '✅ Bestehende Release-Texte für v$semver auf Build +$buildNumber aktualisiert.',
  );
}
