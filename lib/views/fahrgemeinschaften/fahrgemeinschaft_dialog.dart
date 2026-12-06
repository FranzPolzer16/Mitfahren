import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/fahrgemeinschaft.dart';
import '../../models/person.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fahrgemeinschaft_provider.dart';
import '../../providers/person_provider.dart';

class FahrgemeinschaftDialog extends StatefulWidget {
  final Fahrgemeinschaft? existingFahrgemeinschaft;
  final bool initialReadOnly;

  const FahrgemeinschaftDialog({
    super.key,
    this.existingFahrgemeinschaft,
    this.initialReadOnly = false,
  });

  @override
  State<FahrgemeinschaftDialog> createState() => _FahrgemeinschaftDialogState();
}

class _FahrgemeinschaftDialogState extends State<FahrgemeinschaftDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _datumVonController;
  late TextEditingController _datumBisController;
  late TextEditingController _abrechnungsMonatController;

  String? _selectedFahrerId;
  final List<String> _selectedTeilnehmerIds = [];
  List<FahrgemeinschaftTeilnehmer> _teilnehmerListe = [];
  List<FahrstreckeZeitraum> _fahrstrecken = [];
  List<MitfahrerRouteInfo> _mitfahrerRouten = [];
  List<MonatsAbrechnung> _monatsAbrechnungen = [];
  String _selectedAbrechnungsMonat = Fahrgemeinschaft.lastCompletedMonatJahr();
  double? _gesamtEntfernungKm;
  int? _gesamtZeitdauerMinuten;
  bool _isCalculatingRoute = false;
  bool _isCalculatingAbrechnung = false;
  late bool _isReadOnly;

  bool get isEditing => widget.existingFahrgemeinschaft != null;

  void _syncProjectionsFromTeilnehmerListe() {
    _selectedTeilnehmerIds.clear();
    String? firstFahrer;
    for (final t in _teilnehmerListe) {
      if (t.istFahrer && firstFahrer == null && t.personId.isNotEmpty) {
        firstFahrer = t.personId;
      }
      if (t.personId.isNotEmpty &&
          !_selectedTeilnehmerIds.contains(t.personId)) {
        _selectedTeilnehmerIds.add(t.personId);
      }
    }
    _selectedFahrerId = firstFahrer ??
        (_selectedTeilnehmerIds.isNotEmpty
            ? _selectedTeilnehmerIds.first
            : null);
    if (_selectedFahrerId != null) {
      _selectedTeilnehmerIds.remove(_selectedFahrerId);
      _selectedTeilnehmerIds.insert(0, _selectedFahrerId!);
    }
  }

  Fahrgemeinschaft _buildTempFahrgemeinschaft({AppUser? currentUser}) {
    return Fahrgemeinschaft(
      id: widget.existingFahrgemeinschaft?.id ?? '',
      createdByUserId: widget.existingFahrgemeinschaft?.createdByUserId ??
          (currentUser?.id ?? ''),
      createdByUserEmail: widget.existingFahrgemeinschaft?.createdByUserEmail ??
          (currentUser?.email ?? ''),
      datumVon: _datumVonController.text.trim(),
      datumBis: _datumBisController.text.trim(),
      fahrerId: _selectedFahrerId ?? '',
      teilnehmerIds: _selectedTeilnehmerIds,
      teilnehmerListe: _teilnehmerListe,
      fahrstrecken: _fahrstrecken,
      mitfahrerRouten: _mitfahrerRouten,
      gesamtEntfernungKm: _gesamtEntfernungKm,
      gesamtZeitdauerMinuten: _gesamtZeitdauerMinuten,
      monatsAbrechnungen: _monatsAbrechnungen,
    );
  }

  @override
  void initState() {
    super.initState();
    _isReadOnly =
        widget.initialReadOnly && widget.existingFahrgemeinschaft != null;
    final fg = widget.existingFahrgemeinschaft;
    // Im Dialog Fahrgemeinschaft wird als aktuelle Monatsabrechnung immer der letzte abgeschlossene Monat angezeigt
    final initialMonat = Fahrgemeinschaft.lastCompletedMonatJahr();
    _selectedAbrechnungsMonat = initialMonat;
    _abrechnungsMonatController = TextEditingController(text: initialMonat);

    final now = DateTime.now();
    final defaultVon =
        '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.${now.year}';
    final nextMonth = DateTime(now.year, now.month + 1, now.day);
    final defaultBis =
        '${nextMonth.day.toString().padLeft(2, '0')}.${nextMonth.month.toString().padLeft(2, '0')}.${nextMonth.year}';

    _datumVonController = TextEditingController(
      text: fg != null ? fg.datumVonFormatted : defaultVon,
    );
    _datumBisController = TextEditingController(
      text: fg != null ? fg.datumBisFormatted : defaultBis,
    );

    if (fg != null) {
      _teilnehmerListe =
          List<FahrgemeinschaftTeilnehmer>.from(fg.teilnehmerEintraege);
      _fahrstrecken = List<FahrstreckeZeitraum>.from(fg.fahrstrecken);
      _selectedFahrerId = fg.fahrerId.isNotEmpty ? fg.fahrerId : null;
      for (final id in fg.teilnehmerIds) {
        if (!_selectedTeilnehmerIds.contains(id)) {
          _selectedTeilnehmerIds.add(id);
        }
      }
      if (_selectedFahrerId != null &&
          !_selectedTeilnehmerIds.contains(_selectedFahrerId)) {
        _selectedTeilnehmerIds.insert(0, _selectedFahrerId!);
      }
      _mitfahrerRouten = List<MitfahrerRouteInfo>.from(fg.mitfahrerRouten);
      _monatsAbrechnungen = List<MonatsAbrechnung>.from(fg.monatsAbrechnungen);
      _gesamtEntfernungKm = fg.gesamtEntfernungKm;
      _gesamtZeitdauerMinuten = fg.gesamtZeitdauerMinuten;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final personProvider = context.read<PersonProvider>();
      final currentUser = context.read<AuthProvider>().currentUser;
      if (currentUser != null) {
        await personProvider.ensureMissingDistancesOnDialogStart(currentUser);
      }
      if (!mounted) return;
      final persons = personProvider.persons;
      if (fg == null && persons.isNotEmpty && _teilnehmerListe.isEmpty) {
        Person? defaultFahrer;
        if (currentUser != null) {
          defaultFahrer = personProvider.getMyPerson(currentUser);
        }
        defaultFahrer ??= persons.firstWhere(
          (p) => p.istFahrer,
          orElse: () => persons.first,
        );
        setState(() {
          _teilnehmerListe.add(
            FahrgemeinschaftTeilnehmer(
              id: 'tn_${DateTime.now().millisecondsSinceEpoch}_1',
              fahrgemeinschaftId: '',
              personId: defaultFahrer!.id,
              personName: defaultFahrer.fullName,
              rolle: 'Fahrer',
              datumVon: _datumVonController.text.trim(),
              datumBis: _datumBisController.text.trim(),
              reihenfolge: 0,
            ),
          );
          _syncProjectionsFromTeilnehmerListe();
        });
      }

      // Falls Mitfahrer vorhanden sind und noch keine vollständigen Routeninfos vorliegen,
      // automatisch die zeitlichen Fahrstrecken berechnen
      final temp = _buildTempFahrgemeinschaft(currentUser: currentUser);
      final plan = temp.generateFahrstreckenPlan(persons);
      if (plan.anyNeedsRouteCalculation) {
        await _calculateRouteForCurrentDialog(showSnackBar: false);
      } else {
        await _calculateAbrechnungForCurrentDialog(showSnackBar: false);
      }
    });
  }

  @override
  void dispose() {
    _datumVonController.dispose();
    _datumBisController.dispose();
    _abrechnungsMonatController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final oldVon = _datumVonController.text.trim();
    final oldBis = _datumBisController.text.trim();
    final initial =
        Fahrgemeinschaft.parseDate(controller.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      final newDateStr =
          '${picked.day.toString().padLeft(2, '0')}.${picked.month.toString().padLeft(2, '0')}.${picked.year}';
      setState(() {
        controller.text = newDateStr;
        // Teilnehmer-Einträge, die bisher exakt am alten FG-Beginn/-Ende lagen, automatisch mitziehen
        _teilnehmerListe = _teilnehmerListe.map((t) {
          var tVon = t.datumVonFormatted;
          var tBis = t.datumBisFormatted;
          if (controller == _datumVonController &&
              (tVon.isEmpty || tVon == oldVon)) {
            tVon = newDateStr;
          }
          if (controller == _datumBisController &&
              (tBis.isEmpty || tBis == oldBis)) {
            tBis = newDateStr;
          }
          return t.copyWith(datumVon: tVon, datumBis: tBis);
        }).toList();
      });
      await _calculateRouteForCurrentDialog(showSnackBar: false);
    }
  }

  void _shiftDialogMonth(int deltaMonths) {
    final parsed =
        Fahrgemeinschaft.parseMonatJahr(_abrechnungsMonatController.text) ??
            Fahrgemeinschaft.lastCompletedMonatJahrTuple();
    final shifted = DateTime(parsed.jahr, parsed.monat + deltaMonths, 1);
    final formatted =
        Fahrgemeinschaft.formatMonatJahr(shifted.month, shifted.year);
    setState(() {
      _abrechnungsMonatController.text = formatted;
      _selectedAbrechnungsMonat = formatted;
    });
    // Automatisch nur für vollständig abgeschlossene Monate berechnen;
    // laufende/zukünftige Monate werden über den Button "Abrechnen" manuell angestoßen.
    if (Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(
        shifted.month, shifted.year)) {
      _calculateAbrechnungForCurrentDialog(
          showSnackBar: false, isManual: false);
    }
  }

  void _toggleTeilnehmer(String personId, bool selected) {
    final allePersonen = context.read<PersonProvider>().persons;
    Person? person;
    for (final p in allePersonen) {
      if (p.id == personId) {
        person = p;
        break;
      }
    }
    setState(() {
      if (selected) {
        final hasAnyFahrer = _teilnehmerListe.any((t) => t.istFahrer);
        _teilnehmerListe.add(
          FahrgemeinschaftTeilnehmer(
            id: 'tn_${DateTime.now().millisecondsSinceEpoch}_${_teilnehmerListe.length + 1}',
            fahrgemeinschaftId: widget.existingFahrgemeinschaft?.id ?? '',
            personId: personId,
            personName: person?.fullName ?? '',
            rolle: hasAnyFahrer ? 'Mitfahrer' : 'Fahrer',
            datumVon: _datumVonController.text.trim(),
            datumBis: _datumBisController.text.trim(),
            reihenfolge: hasAnyFahrer ? _teilnehmerListe.length : 0,
          ),
        );
      } else {
        _teilnehmerListe.removeWhere((t) => t.personId == personId);
        _mitfahrerRouten.removeWhere((r) => r.mitfahrerId == personId);
        // Falls kein Fahrer mehr vorhanden ist, ersten verbliebenen Eintrag zum Fahrer machen
        if (_teilnehmerListe.isNotEmpty &&
            !_teilnehmerListe.any((t) => t.istFahrer)) {
          _teilnehmerListe[0] =
              _teilnehmerListe[0].copyWith(rolle: 'Fahrer', reihenfolge: 0);
        }
      }
      _syncProjectionsFromTeilnehmerListe();
    });
    _calculateRouteForCurrentDialog(showSnackBar: false);
  }

  void _setFahrer(String personId) {
    final allePersonen = context.read<PersonProvider>().persons;
    Person? person;
    for (final p in allePersonen) {
      if (p.id == personId) {
        person = p;
        break;
      }
    }
    setState(() {
      // Bisherige Fahrer-Einträge auf Mitfahrer umstellen (bei einfachem Wechsel über Dropdown)
      _teilnehmerListe = _teilnehmerListe
          .map((t) => t.istFahrer ? t.copyWith(rolle: 'Mitfahrer') : t)
          .toList();
      final idx = _teilnehmerListe.indexWhere((t) => t.personId == personId);
      if (idx != -1) {
        _teilnehmerListe[idx] = _teilnehmerListe[idx].copyWith(
          rolle: 'Fahrer',
          reihenfolge: 0,
        );
      } else {
        _teilnehmerListe.insert(
          0,
          FahrgemeinschaftTeilnehmer(
            id: 'tn_${DateTime.now().millisecondsSinceEpoch}_0',
            fahrgemeinschaftId: widget.existingFahrgemeinschaft?.id ?? '',
            personId: personId,
            personName: person?.fullName ?? '',
            rolle: 'Fahrer',
            datumVon: _datumVonController.text.trim(),
            datumBis: _datumBisController.text.trim(),
            reihenfolge: 0,
          ),
        );
      }
      _syncProjectionsFromTeilnehmerListe();
    });
    _calculateRouteForCurrentDialog(showSnackBar: false);
  }

  /// Dialog zum Hinzufügen oder Bearbeiten eines zeitlich abgegrenzten Teilnehmer-Eintrags
  /// (unterstützt mehrfache Zeiträume pro Person sowie zeitlich abgegrenzte Fahrerwechsel).
  Future<void> _openTeilnehmerZeitraumDialog(
    List<Person> allePersonen, {
    int? editIndex,
    String? preselectedRolle,
  }) async {
    if (allePersonen.isEmpty) return;
    final existing = editIndex != null ? _teilnehmerListe[editIndex] : null;
    var chosenPersonId = existing?.personId ?? allePersonen.first.id;
    var chosenRolle = existing?.rolle ?? (preselectedRolle ?? 'Mitfahrer');
    final vonCtrl = TextEditingController(
      text: existing != null && existing.datumVonFormatted.isNotEmpty
          ? existing.datumVonFormatted
          : _datumVonController.text.trim(),
    );
    final bisCtrl = TextEditingController(
      text: existing != null && existing.datumBisFormatted.isNotEmpty
          ? existing.datumBisFormatted
          : _datumBisController.text.trim(),
    );

    final result = await showDialog<FahrgemeinschaftTeilnehmer>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: Text(
            existing != null
                ? 'Teilnehmer-Zeitraum bearbeiten'
                : 'Teilnehmer / Zeitraum hinzufügen',
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Dieselbe Person kann mehrfach mit getrennten Zeiträumen (und auch als Fahrer für einen Fahrerwechsel) eingetragen werden.',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue:
                        allePersonen.any((p) => p.id == chosenPersonId)
                            ? chosenPersonId
                            : allePersonen.first.id,
                    decoration: const InputDecoration(
                      labelText: 'Person *',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                    isExpanded: true,
                    items: allePersonen
                        .map(
                          (p) => DropdownMenuItem<String>(
                            value: p.id,
                            child: Text(p.fullName,
                                overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setLocalState(() => chosenPersonId = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: chosenRolle,
                    decoration: const InputDecoration(
                      labelText: 'Rolle *',
                      prefixIcon: Icon(Icons.swap_horiz),
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Fahrer', child: Text('Fahrer')),
                      DropdownMenuItem(
                          value: 'Mitfahrer', child: Text('Mitfahrer')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setLocalState(() => chosenRolle = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: vonCtrl,
                          decoration: InputDecoration(
                            labelText: 'Datum von *',
                            hintText: 'TT.MM.JJJJ',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.calendar_today, size: 18),
                              onPressed: () async {
                                final init =
                                    Fahrgemeinschaft.parseDate(vonCtrl.text) ??
                                        Fahrgemeinschaft.parseDate(
                                            _datumVonController.text) ??
                                        DateTime.now();
                                final p = await showDatePicker(
                                  context: ctx,
                                  initialDate: init,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (p != null) {
                                  vonCtrl.text =
                                      PersonAdresseZeitraum.formatDate(p);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: bisCtrl,
                          decoration: InputDecoration(
                            labelText: 'Datum bis *',
                            hintText: 'TT.MM.JJJJ',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.calendar_today, size: 18),
                              onPressed: () async {
                                final init =
                                    Fahrgemeinschaft.parseDate(bisCtrl.text) ??
                                        Fahrgemeinschaft.parseDate(
                                            _datumBisController.text) ??
                                        DateTime.now();
                                final p = await showDatePicker(
                                  context: ctx,
                                  initialDate: init,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (p != null) {
                                  bisCtrl.text =
                                      PersonAdresseZeitraum.formatDate(p);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () {
                final pName = allePersonen
                        .where((p) => p.id == chosenPersonId)
                        .map((p) => p.fullName)
                        .firstOrNull ??
                    '';
                Navigator.of(ctx).pop(
                  FahrgemeinschaftTeilnehmer(
                    id: existing?.id ??
                        'tn_${DateTime.now().millisecondsSinceEpoch}_${_teilnehmerListe.length + 1}',
                    fahrgemeinschaftId:
                        widget.existingFahrgemeinschaft?.id ?? '',
                    personId: chosenPersonId,
                    personName: pName,
                    rolle: chosenRolle,
                    datumVon:
                        Fahrgemeinschaft.formatDateString(vonCtrl.text.trim()),
                    datumBis:
                        Fahrgemeinschaft.formatDateString(bisCtrl.text.trim()),
                    reihenfolge: chosenRolle == 'Fahrer'
                        ? 0
                        : (_teilnehmerListe.length + 1),
                    updatedAt: DateTime.now().toIso8601String(),
                  ),
                );
              },
              child: const Text('Übernehmen'),
            ),
          ],
        ),
      ),
    );

    vonCtrl.dispose();
    bisCtrl.dispose();

    if (result != null && mounted) {
      setState(() {
        if (editIndex != null) {
          _teilnehmerListe[editIndex] = result;
        } else {
          // Falls ein neuer Fahrer-Zeitraum hinzugefügt wird, der einen bestehenden Fahrer-Zeitraum
          // ab dem Startdatum überlappt, den bisherigen Fahrer-Zeitraum komfortabel am Vortag beenden
          if (result.istFahrer) {
            final newStart = Fahrgemeinschaft.parseDate(result.datumVon);
            if (newStart != null) {
              final dayBefore =
                  DateTime(newStart.year, newStart.month, newStart.day - 1);
              final dayBeforeStr = PersonAdresseZeitraum.formatDate(dayBefore);
              for (int i = 0; i < _teilnehmerListe.length; i++) {
                final existingF = _teilnehmerListe[i];
                if (!existingF.istFahrer) continue;
                final fVon = Fahrgemeinschaft.parseDate(existingF.datumVon);
                final fBis = Fahrgemeinschaft.parseDate(existingF.datumBis);
                if (fVon != null &&
                    !fVon.isAfter(dayBefore) &&
                    (fBis == null || !fBis.isBefore(newStart))) {
                  _teilnehmerListe[i] =
                      existingF.copyWith(datumBis: dayBeforeStr);
                }
              }
            }
          }
          _teilnehmerListe.add(result);
        }
        _syncProjectionsFromTeilnehmerListe();
      });
      await _calculateRouteForCurrentDialog(showSnackBar: false);
    }
  }

  /// Ermittelt für die aktuelle Fahrgemeinschaft die zeitlich abgegrenzten optimalen Fahrstrecken
  /// (nur betroffene bzw. neue Zeiträume, bei [forceRecalculateAll] alle) und aktualisiert
  /// anschließend die Monatsabrechnungen.
  Future<void> _calculateRouteForCurrentDialog({
    bool showSnackBar = true,
    bool forceRecalculateAll = false,
  }) async {
    if (_teilnehmerListe.isEmpty) return;

    final personProvider = context.read<PersonProvider>();
    final fgProvider = context.read<FahrgemeinschaftProvider>();
    final currentUser = context.read<AuthProvider>().currentUser;
    final allePersonen = personProvider.persons;

    setState(() {
      _isCalculatingRoute = true;
    });

    final tempFg = _buildTempFahrgemeinschaft(currentUser: currentUser);

    final optimized = await fgProvider.calculateRouteForFahrgemeinschaft(
      currentUser: currentUser,
      fahrgemeinschaft: tempFg,
      allePersonen: allePersonen,
      persist: isEditing,
      forceRecalculateAll: forceRecalculateAll,
    );

    if (!mounted) return;

    setState(() {
      _isCalculatingRoute = false;
      if (optimized != null) {
        _teilnehmerListe = List<FahrgemeinschaftTeilnehmer>.from(
            optimized.teilnehmerEintraege);
        _fahrstrecken = List<FahrstreckeZeitraum>.from(optimized.fahrstrecken);
        _selectedTeilnehmerIds
          ..clear()
          ..addAll(optimized.teilnehmerIds);
        _selectedFahrerId = optimized.fahrerId.isNotEmpty
            ? optimized.fahrerId
            : _selectedFahrerId;
        _mitfahrerRouten =
            List<MitfahrerRouteInfo>.from(optimized.mitfahrerRouten);
        _monatsAbrechnungen =
            List<MonatsAbrechnung>.from(optimized.monatsAbrechnungen);
        _gesamtEntfernungKm = optimized.gesamtEntfernungKm;
        _gesamtZeitdauerMinuten = optimized.gesamtZeitdauerMinuten;
      }
    });

    await _calculateAbrechnungForCurrentDialog(showSnackBar: false);

    if (showSnackBar && optimized != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Zeitliche Fahrstrecken (${_fahrstrecken.length}) und Monatsabrechnungen wurden aktualisiert.',
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Berechnet die Monatsabrechnung für den im Dialog angegebenen Monat (Notation MM/JJJJ)
  /// und speichert sie für diese Fahrgemeinschaft.
  /// - Automatisch ([isManual] = false): nur für vollständig in der Vergangenheit liegende Monate
  ///   innerhalb des Gültigkeitszeitraums.
  /// - Manuell ([isManual] = true): auch für laufende/zukünftige Monate, sofern sie innerhalb
  ///   des Gültigkeitszeitraums der Fahrgemeinschaft liegen.
  Future<void> _calculateAbrechnungForCurrentDialog({
    bool showSnackBar = true,
    bool isManual = false,
  }) async {
    if (_selectedFahrerId == null || _selectedTeilnehmerIds.isEmpty) return;

    final rawMonat = _abrechnungsMonatController.text.trim();
    final parsed = Fahrgemeinschaft.parseMonatJahr(rawMonat);
    if (parsed == null) {
      if (showSnackBar && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Bitte geben Sie den abzurechnenden Monat in der Notation MM/JJJJ an (z. B. 10/2026).',
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final formattedMonat =
        Fahrgemeinschaft.formatMonatJahr(parsed.monat, parsed.jahr);
    final personProvider = context.read<PersonProvider>();
    final fgProvider = context.read<FahrgemeinschaftProvider>();
    final currentUser = context.read<AuthProvider>().currentUser;
    final allePersonen = personProvider.persons;

    final tempFg = _buildTempFahrgemeinschaft(currentUser: currentUser);

    final isPastCompleted = Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(
      parsed.monat,
      parsed.jahr,
    );
    final isInValidityRange = tempFg.isMonatInGueltigkeitszeitraum(
      parsed.monat,
      parsed.jahr,
    );

    if (!isManual && (!isPastCompleted || !isInValidityRange)) {
      return;
    }

    if (isManual && !isPastCompleted && !isInValidityRange) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Monatsabrechnung für $formattedMonat nicht möglich: Der Monat liegt ganz oder teilweise in der Zukunft und außerhalb des Gültigkeitszeitraums (${tempFg.zeitraumFormatted}).',
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    setState(() {
      _isCalculatingAbrechnung = true;
      _abrechnungsMonatController.text = formattedMonat;
      _selectedAbrechnungsMonat = formattedMonat;
    });

    final updatedFg = await fgProvider.calculateAbrechnungForFahrgemeinschaft(
      currentUser: currentUser,
      fahrgemeinschaft: tempFg,
      allePersonen: allePersonen,
      monat: formattedMonat,
      persist: isEditing,
      isManual: isManual,
    );

    if (!mounted) return;

    setState(() {
      _isCalculatingAbrechnung = false;
      if (updatedFg != null) {
        _teilnehmerListe = List<FahrgemeinschaftTeilnehmer>.from(
            updatedFg.teilnehmerEintraege);
        _fahrstrecken = List<FahrstreckeZeitraum>.from(updatedFg.fahrstrecken);
        _selectedTeilnehmerIds
          ..clear()
          ..addAll(updatedFg.teilnehmerIds);
        _selectedFahrerId = updatedFg.fahrerId.isNotEmpty
            ? updatedFg.fahrerId
            : _selectedFahrerId;
        _mitfahrerRouten =
            List<MitfahrerRouteInfo>.from(updatedFg.mitfahrerRouten);
        _monatsAbrechnungen =
            List<MonatsAbrechnung>.from(updatedFg.monatsAbrechnungen);
        _gesamtEntfernungKm = updatedFg.gesamtEntfernungKm;
        _gesamtZeitdauerMinuten = updatedFg.gesamtZeitdauerMinuten;
      }
    });

    if (showSnackBar && mounted) {
      if (updatedFg != null) {
        final abr = updatedFg.getAbrechnungForMonat(formattedMonat);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Abrechnung für $formattedMonat erstellt: '
              'Gesamtkosten ${abr?.gesamtKostenFormatted ?? "0,00 €"} (${abr?.anzahlFahrttage ?? 0} Fahrttage).',
            ),
            backgroundColor: Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (fgProvider.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(fgProvider.errorMessage!),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  MitfahrerRouteInfo? _getRouteInfoForMitfahrer(String personId) {
    for (final r in _mitfahrerRouten) {
      if (r.mitfahrerId == personId) return r;
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_teilnehmerListe.isEmpty || !_teilnehmerListe.any((t) => t.istFahrer)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Bitte wählen Sie mindestens einen Fahrer mit gültigem Zeitraum aus.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final currentUser = context.read<AuthProvider>().currentUser;
    if (currentUser == null) return;

    final fgProvider = context.read<FahrgemeinschaftProvider>();
    final allePersonen = context.read<PersonProvider>().persons;

    final tempFg = _buildTempFahrgemeinschaft(currentUser: currentUser);
    final validationErrors =
        tempFg.validateTeilnehmerListe(allePersonen: allePersonen);
    if (validationErrors.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(validationErrors.first),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final primaryFahrerId = _selectedFahrerId ??
        _teilnehmerListe.firstWhere((t) => t.istFahrer).personId;
    final orderedTeilnehmerIds = <String>[
      primaryFahrerId,
      ..._selectedTeilnehmerIds.where((id) => id != primaryFahrerId),
    ];

    bool success;
    if (isEditing) {
      success = await fgProvider.updateFahrgemeinschaft(
        currentUser: currentUser,
        id: widget.existingFahrgemeinschaft!.id,
        datumVon: _datumVonController.text.trim(),
        datumBis: _datumBisController.text.trim(),
        fahrerId: primaryFahrerId,
        teilnehmerIds: orderedTeilnehmerIds,
        teilnehmerListe: _teilnehmerListe,
        existingFahrstrecken: _fahrstrecken,
        allePersonen: allePersonen,
      );
    } else {
      success = await fgProvider.createFahrgemeinschaft(
        currentUser: currentUser,
        datumVon: _datumVonController.text.trim(),
        datumBis: _datumBisController.text.trim(),
        fahrerId: primaryFahrerId,
        teilnehmerIds: orderedTeilnehmerIds,
        teilnehmerListe: _teilnehmerListe,
        allePersonen: allePersonen,
      );
    }

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing
                ? 'Fahrgemeinschaft erfolgreich aktualisiert.'
                : 'Fahrgemeinschaft erfolgreich angelegt.',
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(fgProvider.errorMessage ?? 'Speichern fehlgeschlagen.'),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final personProvider = context.watch<PersonProvider>();
    final fgProvider = context.watch<FahrgemeinschaftProvider>();
    final allePersonen = personProvider.persons;

    Person? selectedFahrer;
    if (_selectedFahrerId != null) {
      for (final p in allePersonen) {
        if (p.id == _selectedFahrerId) {
          selectedFahrer = p;
          break;
        }
      }
    }

    // Reihenfolge der Mitfahrer bestimmen:
    // Zuerst gemäß der berechneten Abhol-Reihenfolge (_mitfahrerRouten), danach eventuelle restliche Mitfahrer
    final orderedMitfahrerIds = <String>[];
    final sortedRouten = List<MitfahrerRouteInfo>.from(_mitfahrerRouten)
      ..sort((a, b) => a.reihenfolge.compareTo(b.reihenfolge));
    for (final r in sortedRouten) {
      if (_selectedTeilnehmerIds.contains(r.mitfahrerId) &&
          r.mitfahrerId != _selectedFahrerId &&
          !orderedMitfahrerIds.contains(r.mitfahrerId)) {
        orderedMitfahrerIds.add(r.mitfahrerId);
      }
    }
    for (final id in _selectedTeilnehmerIds) {
      if (id != _selectedFahrerId && !orderedMitfahrerIds.contains(id)) {
        orderedMitfahrerIds.add(id);
      }
    }

    // Teilnehmer sortiert: Fahrer zuerst, danach alle Mitfahrer in der ermittelten Abhol-Reihenfolge
    final teilnehmerPersonen = <Person>[];
    if (selectedFahrer != null) {
      teilnehmerPersonen.add(selectedFahrer);
    }
    for (final mId in orderedMitfahrerIds) {
      for (final p in allePersonen) {
        if (p.id == mId) {
          teilnehmerPersonen.add(p);
          break;
        }
      }
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Dialog-Kopfzeile
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      foregroundColor: theme.colorScheme.onPrimaryContainer,
                      child: const Icon(Icons.groups_outlined, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Fahrgemeinschaft',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            _isReadOnly
                                ? 'Details & Abhol-Reihenfolge der Fahrgemeinschaft'
                                : (isEditing
                                    ? 'Fahrgemeinschaft bearbeiten'
                                    : 'Neue Fahrgemeinschaft anlegen'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isReadOnly)
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.edit, size: 16),
                        label: const Text('Bearbeiten'),
                        onPressed: () {
                          setState(() {
                            _isReadOnly = false;
                          });
                        },
                      ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Schließen',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 20),

                // 1. ZEITRAUM: Datum von & Datum bis
                Text(
                  'Zeitraum',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth > 420) {
                      return Row(
                        children: [
                          Expanded(child: _buildDatumVonField()),
                          const SizedBox(width: 16),
                          Expanded(child: _buildDatumBisField()),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        _buildDatumVonField(),
                        const SizedBox(height: 12),
                        _buildDatumBisField(),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 24),

                // 2. TEILNEHMER- & FAHRERAUSWAHL INKL. ZEITLICHER ZUGEHÖRIGKEIT (VON/BIS)
                _buildTeilnehmerSelectionSection(theme, allePersonen),
                const SizedBox(height: 24),

                // 3. KFZ-DATEN DES FAHRERS (Marke, Typ, Zusatzfeld, Kennzeichen, Kosten pro KM)
                _buildFahrerKfzSection(theme, selectedFahrer),

                const SizedBox(height: 24),

                // 3b. ZEITLICHE FAHRSTRECKEN (TABELLENBLATT 'Fahrstrecken' MIT GRUND & GÜLTIGKEIT)
                _buildFahrstreckenZeitraemeSection(theme, allePersonen),

                const SizedBox(height: 24),

                // 4. TEILNEHMER-LISTE INKL. MITFAHRER-REIHENFOLGE, KILOMETER & ZEITDAUER
                _buildTeilnehmerDetailsSection(
                  theme,
                  teilnehmerPersonen,
                  orderedMitfahrerIds,
                ),

                const SizedBox(height: 24),

                // 5. MONATSABRECHNUNG (VERGÜTUNG FAHRER & AUFTEILUNG AUF DIE MITFAHRENDEN)
                _buildMonatsAbrechnungSection(theme, allePersonen),

                const SizedBox(height: 24),

                // Aktionsbuttons unten
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(_isReadOnly ? 'Schließen' : 'Abbrechen'),
                    ),
                    if (!_isReadOnly) ...[
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        icon: fgProvider.isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check),
                        label: Text(
                          fgProvider.isLoading
                              ? 'Wird gespeichert...'
                              : (isEditing
                                  ? 'Änderungen speichern'
                                  : 'Fahrgemeinschaft speichern'),
                        ),
                        onPressed: fgProvider.isLoading ? null : _save,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDatumVonField() {
    return TextFormField(
      controller: _datumVonController,
      readOnly: _isReadOnly,
      decoration: InputDecoration(
        labelText: 'Datum von *',
        hintText: 'TT.MM.JJJJ',
        prefixIcon: const Icon(Icons.calendar_today_outlined),
        suffixIcon: !_isReadOnly
            ? IconButton(
                icon: const Icon(Icons.edit_calendar_outlined),
                tooltip: 'Datum auswählen',
                onPressed: () => _pickDate(_datumVonController),
              )
            : null,
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) {
          return 'Datum von ist erforderlich';
        }
        return null;
      },
    );
  }

  Widget _buildDatumBisField() {
    return TextFormField(
      controller: _datumBisController,
      readOnly: _isReadOnly,
      decoration: InputDecoration(
        labelText: 'Datum bis *',
        hintText: 'TT.MM.JJJJ',
        prefixIcon: const Icon(Icons.event_outlined),
        suffixIcon: !_isReadOnly
            ? IconButton(
                icon: const Icon(Icons.edit_calendar_outlined),
                tooltip: 'Datum auswählen',
                onPressed: () => _pickDate(_datumBisController),
              )
            : null,
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) {
          return 'Datum bis ist erforderlich';
        }
        return null;
      },
    );
  }

  /// Verwaltung & Anzeige der zeitlich abgegrenzten Teilnehmer-Einträge (von/bis, Mehrfach-Zeiträume & Fahrerwechsel)
  Widget _buildTeilnehmerSelectionSection(
      ThemeData theme, List<Person> allePersonen) {
    final personById = <String, Person>{for (final p in allePersonen) p.id: p};
    final tempFg = _buildTempFahrgemeinschaft();
    final validationErrors =
        tempFg.validateTeilnehmerListe(allePersonen: allePersonen);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.person_add_alt_1_outlined,
                      color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Teilnehmer & Zeiträume (${_teilnehmerListe.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (!_isReadOnly && allePersonen.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.directions_car_outlined, size: 16),
                      label: const Text('Fahrer-Zeitraum'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _openTeilnehmerZeitraumDialog(
                        allePersonen,
                        preselectedRolle: 'Fahrer',
                      ),
                    ),
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Mitfahrer / Zeitraum'),
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _openTeilnehmerZeitraumDialog(
                        allePersonen,
                        preselectedRolle: 'Mitfahrer',
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Jeder Teilnehmer-Eintrag besitzt ein Datum von/bis. Dieselbe Person kann mehrfach mit verschiedenen Zeiträumen eingetragen werden – auch ein zeitlicher Fahrerwechsel ist möglich.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (validationErrors.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: theme.colorScheme.error.withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: validationErrors
                    .map(
                      (err) => Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.warning_amber_rounded,
                                size: 16, color: theme.colorScheme.error),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                err,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onErrorContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (_teilnehmerListe.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text('Noch keine Teilnehmer-Zeiträume eingetragen.'),
            )
          else
            ...List.generate(_teilnehmerListe.length, (idx) {
              final entry = _teilnehmerListe[idx];
              final person = personById[entry.personId];
              final displayName = person?.fullName ??
                  (entry.personName.isNotEmpty
                      ? entry.personName
                      : entry.personId);
              final isDriver = entry.istFahrer;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDriver
                        ? theme.colorScheme.primary.withValues(alpha: 0.6)
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isDriver ? Icons.directions_car : Icons.event_seat,
                      size: 18,
                      color: isDriver
                          ? theme.colorScheme.primary
                          : theme.colorScheme.tertiary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                displayName,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isDriver
                                      ? theme.colorScheme.primaryContainer
                                      : theme.colorScheme.tertiaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isDriver ? 'Fahrer' : 'Mitfahrer',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isDriver
                                        ? theme.colorScheme.onPrimaryContainer
                                        : theme.colorScheme.onTertiaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Zeitraum: ${entry.zeitraumFormatted}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_isReadOnly) ...[
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        tooltip: 'Zeitraum / Rolle bearbeiten',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openTeilnehmerZeitraumDialog(
                          allePersonen,
                          editIndex: idx,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.delete_outline,
                            size: 18, color: theme.colorScheme.error),
                        tooltip: 'Eintrag entfernen',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() {
                            _teilnehmerListe.removeAt(idx);
                            _syncProjectionsFromTeilnehmerListe();
                          });
                          _calculateRouteForCurrentDialog(showSnackBar: false);
                        },
                      ),
                    ],
                  ],
                ),
              );
            }),
          if (!_isReadOnly && allePersonen.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Text(
              'Schnellauswahl (fügt Person für den gesamten FG-Zeitraum hinzu oder entfernt sie):',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: allePersonen.map((person) {
                final isSelected = _selectedTeilnehmerIds.contains(person.id);
                final isFahrer = _teilnehmerListe.any(
                  (t) => t.personId == person.id && t.istFahrer,
                );
                return FilterChip(
                  selected: isSelected,
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isFahrer
                            ? Icons.directions_car
                            : (isSelected
                                ? Icons.event_seat
                                : Icons.person_outline),
                        size: 16,
                        color: isFahrer
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(person.fullName),
                    ],
                  ),
                  onSelected: (selected) =>
                      _toggleTeilnehmer(person.id, selected),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  /// Anzeige aller automatisch erzeugten, zeitlich abgegrenzten optimalen Fahrstrecken
  /// (entspricht dem eigenen Tabellenblatt 'Fahrstrecken', Option B).
  Widget _buildFahrstreckenZeitraemeSection(
      ThemeData theme, List<Person> allePersonen) {
    final personById = <String, Person>{for (final p in allePersonen) p.id: p};
    final tempFg = _buildTempFahrgemeinschaft();
    final strecken =
        _fahrstrecken.isNotEmpty ? _fahrstrecken : tempFg.effektiveFahrstrecken;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: theme.colorScheme.secondary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.alt_route, color: theme.colorScheme.secondary),
                  const SizedBox(width: 8),
                  Text(
                    'Zeitliche Fahrstrecken (${strecken.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              FilledButton.tonalIcon(
                icon: _isCalculatingRoute
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 16),
                label: Text(_isCalculatingRoute
                    ? 'Berechne...'
                    : 'Fahrstrecken aktualisieren'),
                style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact),
                onPressed: _isCalculatingRoute
                    ? null
                    : () => _calculateRouteForCurrentDialog(showSnackBar: true),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Automatisch erzeugte optimale Fahrstrecken je Gültigkeitszeitraum (Basis für die Monatsabrechnung). Bei Änderungen werden nur betroffene Zeiträume neu ermittelt.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          if (strecken.isEmpty)
            Text(
              'Noch keine Fahrstrecken vorhanden.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            ...List.generate(strecken.length, (idx) {
              final fs = strecken[idx];
              final fName = fs.fahrerName.isNotEmpty
                  ? fs.fahrerName
                  : (personById[fs.fahrerId]?.fullName ?? fs.fahrerId);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${idx + 1}. ${fs.zeitraumFormatted}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        if (fs.grund.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.tertiaryContainer
                                  .withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Grund: ${fs.grund}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Fahrer: ${fName.isNotEmpty ? fName : "Kein Fahrer"}'
                      '${fs.gesamtEntfernungFormatted.isNotEmpty ? " • Gesamt: ${fs.gesamtEntfernungFormatted}" : ""}'
                      '${fs.gesamtZeitdauerFormatted.isNotEmpty ? " (${fs.gesamtZeitdauerFormatted})" : ""}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (fs.mitfahrerRouten.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Keine aktiven Mitfahrer in diesem Zeitraum.',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      )
                    else ...[
                      const SizedBox(height: 6),
                      ...fs.mitfahrerRouten.map((r) {
                        final mName = personById[r.mitfahrerId]?.fullName ??
                            r.mitfahrerId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '  ${r.reihenfolge}. Stopp: $mName '
                            '(${r.entfernungFormatted} • ${r.zeitdauerFormatted})'
                            '${r.vonPersonName.isNotEmpty ? " ab ${r.vonPersonName}" : ""}',
                            style: theme.textTheme.labelSmall,
                          ),
                        );
                      }),
                      if (fs.letzteEtappeArbeitsplatzKm > 0)
                        Text(
                          '  Ziel: Arbeitsplatz '
                          '(${fs.letzteEtappeArbeitsplatzKm.toStringAsFixed(1).replaceAll('.', ',')} km'
                          '${fs.letzteEtappeArbeitsplatzMinuten > 0 ? " • ${fs.letzteEtappeArbeitsplatzMinuten} Min." : ""})',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  /// Anzeige der Kfz-Daten des Fahrers: Marke, Typ, Zusatzfeld, Kennzeichen und Kosten pro KM
  Widget _buildFahrerKfzSection(ThemeData theme, Person? fahrer) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: theme.colorScheme.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.directions_car_filled,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  fahrer != null
                      ? 'Kfz-Daten des Fahrers (${fahrer.fullName})'
                      : 'Kfz-Daten des Fahrers',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (fahrer == null)
            Text(
              'Bitte wählen Sie einen Fahrer aus, um dessen Kfz-Daten anzuzeigen.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else ...[
            Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                _buildKfzDataBox(
                  theme: theme,
                  icon: Icons.branding_watermark_outlined,
                  label: 'Marke',
                  value: fahrer.kfzMarke.isNotEmpty
                      ? fahrer.kfzMarke
                      : 'Keine Angabe',
                ),
                _buildKfzDataBox(
                  theme: theme,
                  icon: Icons.commute_outlined,
                  label: 'Typ',
                  value:
                      fahrer.kfzTyp.isNotEmpty ? fahrer.kfzTyp : 'Keine Angabe',
                ),
                _buildKfzDataBox(
                  theme: theme,
                  icon: Icons.info_outline,
                  label: 'Zusatzfeld',
                  value: fahrer.kfzZusatz.isNotEmpty
                      ? fahrer.kfzZusatz
                      : 'Keine Angabe',
                ),
                _buildKfzDataBox(
                  theme: theme,
                  icon: Icons.pin_outlined,
                  label: 'Kennzeichen',
                  value: fahrer.kennzeichen.isNotEmpty
                      ? fahrer.kennzeichen
                      : 'Keine Angabe',
                ),
                _buildKfzDataBox(
                  theme: theme,
                  icon: Icons.euro_outlined,
                  label: 'Kosten pro KM',
                  value: fahrer.kostenProKm > 0
                      ? '${fahrer.kostenProKm.toStringAsFixed(2).replaceAll('.', ',')} €/km'
                      : 'Keine Angabe',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildKfzDataBox({
    required ThemeData theme,
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 130),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Anzeige der Details zu jedem Teilnehmer (Fahrer + Mitfahrer in der optimalen Abhol-Reihenfolge)
  /// inkl. Button zur Routenberechnung pro Fahrgemeinschaft sowie Kilometer & Zeitdauer pro Mitfahrer.
  Widget _buildTeilnehmerDetailsSection(
    ThemeData theme,
    List<Person> teilnehmerPersonen,
    List<String> orderedMitfahrerIds,
  ) {
    final anzahlMitfahrer = orderedMitfahrerIds.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Teilnehmer & Abhol-Reihenfolge (${teilnehmerPersonen.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  teilnehmerPersonen.isEmpty
                      ? 'Keine Teilnehmer gewählt'
                      : '1 Fahrer • $anzahlMitfahrer Mitfahrer (sortiert nach schnellster Route zum Ziel)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (anzahlMitfahrer > 0)
              FilledButton.tonalIcon(
                icon: _isCalculatingRoute
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.alt_route, size: 18),
                label: Text(
                  _isCalculatingRoute
                      ? 'Berechne Route...'
                      : 'Reihenfolge & Route berechnen',
                ),
                onPressed: _isCalculatingRoute
                    ? null
                    : () => _calculateRouteForCurrentDialog(showSnackBar: true),
              ),
          ],
        ),
        if (anzahlMitfahrer > 0 &&
            (_gesamtEntfernungKm != null ||
                _gesamtZeitdauerMinuten != null)) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color:
                  theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.colorScheme.secondary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.map_outlined,
                  size: 18,
                  color: theme.colorScheme.secondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Optimale Google-Maps-Route (Fahrer → alle Mitfahrer → Ziel): '
                    '${_gesamtEntfernungKm != null ? "${_gesamtEntfernungKm!.toStringAsFixed(1).replaceAll('.', ',')} km Gesamtstrecke" : ""}'
                    '${_gesamtEntfernungKm != null && _gesamtZeitdauerMinuten != null ? " • " : ""}'
                    '${_gesamtZeitdauerMinuten != null ? "ca. $_gesamtZeitdauerMinuten Min. Gesamtfahrzeit" : ""}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (teilnehmerPersonen.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
                'Noch keine Teilnehmer für diese Fahrgemeinschaft ausgewählt.'),
          )
        else
          ...teilnehmerPersonen.map((person) {
            final isFahrer = person.id == _selectedFahrerId;
            final mitfahrerIndex =
                isFahrer ? null : (orderedMitfahrerIds.indexOf(person.id) + 1);
            final routeInfo =
                isFahrer ? null : _getRouteInfoForMitfahrer(person.id);
            return _buildTeilnehmerCard(
              theme,
              person,
              isFahrer,
              mitfahrerPosition: mitfahrerIndex,
              routeInfo: routeInfo,
            );
          }),
      ],
    );
  }

  Widget _buildTeilnehmerCard(
    ThemeData theme,
    Person person,
    bool isFahrer, {
    int? mitfahrerPosition,
    MitfahrerRouteInfo? routeInfo,
  }) {
    final pos = routeInfo?.reihenfolge ?? mitfahrerPosition ?? 1;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isFahrer
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
          width: isFahrer ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kopfzeile: Name + Rolle (Fahrer / Mitfahrer mit Abhol-Position) + Aktionen
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: isFahrer
                      ? theme.colorScheme.primary
                      : theme.colorScheme.tertiaryContainer,
                  foregroundColor: isFahrer
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onTertiaryContainer,
                  child: isFahrer
                      ? const Icon(Icons.directions_car, size: 18)
                      : Text(
                          '$pos.',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.fullName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (!isFahrer)
                        Text(
                          '$pos. Mitfahrer in der Abhol-Reihenfolge',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.tertiary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isFahrer
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.tertiaryContainer
                            .withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isFahrer ? Icons.directions_car : Icons.event_seat,
                        size: 14,
                        color: isFahrer
                            ? theme.colorScheme.primary
                            : theme.colorScheme.tertiary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isFahrer ? 'Fahrer (Start)' : '$pos. Mitfahrer',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isFahrer
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onTertiaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_isReadOnly && !isFahrer) ...[
                  const SizedBox(width: 6),
                  TextButton.icon(
                    icon: const Icon(Icons.directions_car_outlined, size: 16),
                    label: const Text('Als Fahrer',
                        style: TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _setFahrer(person.id),
                  ),
                ],
                if (!_isReadOnly) ...[
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, size: 18),
                    tooltip: 'Teilnehmer entfernen',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _toggleTeilnehmer(person.id, false),
                  ),
                ],
              ],
            ),

            // Pro Mitfahrer abgelegte & angezeigte Routen-Informationen:
            // Anzahl der Kilometer und Zeitdauer zum nächsten Mitfahrer
            // von der Adresse des Fahrers bzw. von der Adresse des vorherigen Mitfahrers
            if (!isFahrer) ...[
              const SizedBox(height: 10),
              _buildMitfahrerRouteBanner(theme, pos, routeInfo),
            ],

            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Geforderte Teilnehmer-Felder:
            // 1. Adressdaten des Wohnortes
            // 2. Entfernung zum Arbeitsplatz
            // 3. Telefonnummer
            // 4. E-Mail-Adresse
            // (+ bei Mitfahrern zusätzlich Anzahl der Kilometer & Zeitdauer von Fahrer/vorherigem Mitfahrer)
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 460;
                final items = [
                  _buildParticipantInfoItem(
                    theme: theme,
                    icon: Icons.home_outlined,
                    label: 'Adressdaten des Wohnortes',
                    value: person.adresse.isNotEmpty
                        ? person.adresse
                        : 'Keine Angabe',
                  ),
                  _buildParticipantInfoItem(
                    theme: theme,
                    icon: Icons.route_outlined,
                    label: 'Entfernung zum Arbeitsplatz',
                    value: person.entfernungWohnortArbeitsplatz > 0
                        ? person.entfernungFormatted
                        : 'Keine Angabe',
                  ),
                  _buildParticipantInfoItem(
                    theme: theme,
                    icon: Icons.phone_outlined,
                    label: 'Telefonnummer',
                    value: person.telefonnummer.isNotEmpty
                        ? person.telefonnummer
                        : 'Keine Angabe',
                  ),
                  _buildParticipantInfoItem(
                    theme: theme,
                    icon: Icons.email_outlined,
                    label: 'E-Mail-Adresse',
                    value:
                        person.email.isNotEmpty ? person.email : 'Keine Angabe',
                  ),
                ];

                if (isWide) {
                  return Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: items[0]),
                          const SizedBox(width: 12),
                          Expanded(child: items[1]),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: items[2]),
                          const SizedBox(width: 12),
                          Expanded(child: items[3]),
                        ],
                      ),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    items[0],
                    const SizedBox(height: 6),
                    items[1],
                    const SizedBox(height: 6),
                    items[2],
                    const SizedBox(height: 6),
                    items[3],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Zeigt für einen Mitfahrer die Anzahl der Kilometer und die Zeitdauer
  /// von der Adresse des Fahrers (beim 1. Mitfahrer) bzw. von der Adresse
  /// des vorherigen Mitfahrers (ab dem 2. Mitfahrer) an.
  Widget _buildMitfahrerRouteBanner(
    ThemeData theme,
    int position,
    MitfahrerRouteInfo? routeInfo,
  ) {
    final isFromFahrer =
        routeInfo != null ? routeInfo.vonIstFahrer : (position == 1);
    final herkunftHeader = isFromFahrer
        ? 'Anfahrt von der Adresse des Fahrers'
        : 'Anfahrt von der Adresse des vorherigen Mitfahrers';
    final vonDetails = routeInfo != null &&
            (routeInfo.vonPersonName.isNotEmpty ||
                routeInfo.vonAdresse.isNotEmpty)
        ? [
            if (routeInfo.vonPersonName.isNotEmpty) routeInfo.vonPersonName,
            if (routeInfo.vonAdresse.isNotEmpty) routeInfo.vonAdresse,
          ].join(' • ')
        : '';

    final kmText = routeInfo != null
        ? routeInfo.entfernungFormatted
        : (_isCalculatingRoute ? 'Wird berechnet...' : 'Noch nicht berechnet');
    final dauerText = routeInfo != null
        ? routeInfo.zeitdauerFormatted
        : (_isCalculatingRoute ? 'Wird berechnet...' : 'Noch nicht berechnet');

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.tertiary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.alt_route,
                size: 16,
                color: theme.colorScheme.tertiary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$position. Stopp – $herkunftHeader',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
          if (vonDetails.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Startadresse: $vonDetails',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.straighten,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Anzahl der Kilometer: ',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    kmText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Zeitdauer: ',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    dauerText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantInfoItem({
    required ThemeData theme,
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              SelectableText(
                value,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Monatsabrechnung für diese Fahrgemeinschaft:
  /// - Eingabefeld für den abzurechnenden Monat in der Notation MM/JJJJ + Button "Abrechnen"
  /// - Anzeige der Gesamtkosten (Vergütung für den Fahrer) und der Aufteilung auf die Mitfahrenden
  /// - Anzeige der Teilstrecken-Berechnung ab dem 1. Mitfahrer (inkl. Hin- und Rückfahrt)
  Widget _buildMonatsAbrechnungSection(
      ThemeData theme, List<Person> allePersonen) {
    final tempFg = _buildTempFahrgemeinschaft();

    final selectedMonatDisplay =
        Fahrgemeinschaft.formatMonatJahrDisplay(_selectedAbrechnungsMonat);
    final isSelectedPastCompleted =
        Fahrgemeinschaft.isMonatStringVollstaendigInVergangenheit(
            selectedMonatDisplay);
    final isSelectedInValidityRange =
        tempFg.isMonatStringInGueltigkeitszeitraum(selectedMonatDisplay);
    final savedAbrechnung = tempFg.getAbrechnungForMonat(selectedMonatDisplay);
    final activeAbrechnung = savedAbrechnung ??
        ((isSelectedPastCompleted &&
                isSelectedInValidityRange &&
                allePersonen.isNotEmpty)
            ? tempFg.calculateMonatsAbrechnung(
                monat: selectedMonatDisplay,
                allePersonen: allePersonen,
              )
            : null);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.secondary.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.receipt_long, color: theme.colorScheme.secondary),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Monatsabrechnung (${activeAbrechnung?.monatFormatted ?? Fahrgemeinschaft.formatMonatJahrDisplay(_selectedAbrechnungsMonat)})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Text(
                          'Mo–Fr ohne Feiertage • Hin- & Rückfahrt (×2) • Beginn- & Ende-Datum berücksichtigt',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton.outlined(
                    icon: const Icon(Icons.chevron_left, size: 18),
                    tooltip: 'Vorheriger Monat',
                    visualDensity: VisualDensity.compact,
                    onPressed: _isCalculatingAbrechnung
                        ? null
                        : () => _shiftDialogMonth(-1),
                  ),
                  SizedBox(
                    width: 135,
                    child: TextFormField(
                      controller: _abrechnungsMonatController,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        labelText: 'Monat (MM/JJJJ)',
                        hintText: '11/2026',
                        isDense: true,
                        filled: true,
                        fillColor: theme.colorScheme.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onFieldSubmitted: (_) =>
                          _calculateAbrechnungForCurrentDialog(
                        showSnackBar: true,
                        isManual: true,
                      ),
                    ),
                  ),
                  IconButton.outlined(
                    icon: const Icon(Icons.chevron_right, size: 18),
                    tooltip: 'Nächster Monat',
                    visualDensity: VisualDensity.compact,
                    onPressed: _isCalculatingAbrechnung
                        ? null
                        : () => _shiftDialogMonth(1),
                  ),
                  FilledButton.tonalIcon(
                    icon: _isCalculatingAbrechnung
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.calculate_outlined, size: 18),
                    label: Text(
                      _isCalculatingAbrechnung ? 'Rechne ab...' : 'Abrechnen',
                    ),
                    onPressed: _isCalculatingAbrechnung
                        ? null
                        : () => _calculateAbrechnungForCurrentDialog(
                              showSnackBar: true,
                              isManual: true,
                            ),
                  ),
                ],
              ),
            ],
          ),

          // Gespeicherte Monatsabrechnungen zur Auswahl
          if (_monatsAbrechnungen.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _monatsAbrechnungen.map((saved) {
                final savedMonat = saved.monatFormatted;
                final isSelected =
                    savedMonat == (activeAbrechnung?.monatFormatted ?? '');
                return ChoiceChip(
                  label: Text(
                    '$savedMonat: ${saved.gesamtKostenFormatted} (${saved.anzahlFahrttage} Tage)',
                    style: const TextStyle(fontSize: 12),
                  ),
                  selected: isSelected,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) {
                    setState(() {
                      _selectedAbrechnungsMonat = savedMonat;
                      _abrechnungsMonatController.text = savedMonat;
                    });
                  },
                );
              }).toList(),
            ),
          ],

          if (activeAbrechnung == null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 18,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      !isSelectedPastCompleted && isSelectedInValidityRange
                          ? 'Für $selectedMonatDisplay liegt noch keine automatische Monatsabrechnung vor (Monat noch nicht vollständig abgeschlossen). Sie können sie über „Abrechnen“ manuell anstoßen.'
                          : (!isSelectedInValidityRange
                              ? 'Für $selectedMonatDisplay liegt keine Monatsabrechnung vor, da der Monat außerhalb des Gültigkeitszeitraums (${tempFg.zeitraumFormatted}) liegt.'
                              : 'Für $selectedMonatDisplay liegt noch keine Monatsabrechnung vor.'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (activeAbrechnung != null) ...[
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 14),

            // Übersicht: Gesamtkosten (Vergütung für Fahrer) + Zeitraum & Fahrttage
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gesamtkosten / Vergütung Fahrer (${activeAbrechnung.monatFormatted})',
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onPrimary
                              .withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activeAbrechnung.gesamtKostenFormatted,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                      Text(
                        '${activeAbrechnung.verguetungFahrerProTagFormatted} pro Fahrttag (Hin- & Rückfahrt)',
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onPrimary
                              .withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Berücksichtigter Abrechnungszeitraum',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${activeAbrechnung.anzahlFahrttage} Fahrttage (Mo–Fr)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${activeAbrechnung.zeitraumVon} – ${activeAbrechnung.zeitraumBis}'
                        '${activeAbrechnung.anzahlFeiertageWerktags > 0 ? " (${activeAbrechnung.anzahlFeiertageWerktags} Feiertag(e) abgezogen)" : " (keine Feiertage an Mo–Fr)"}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (activeAbrechnung.feiertageListe.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Berücksichtigte Feiertage (keine Fahrt): ${activeAbrechnung.feiertageListe.join(", ")}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],

            // Vergütung pro Fahrer bei Fahrerwechsel im Monat
            if (activeAbrechnung.hatMehrereFahrer) ...[
              const SizedBox(height: 14),
              Text(
                'Vergütung je Fahrer (Fahrerwechsel im Monat ${activeAbrechnung.monatFormatted}):',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: activeAbrechnung.fahrerAufteilung.map((fa) {
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.directions_car,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Text(
                          '${fa.fahrerName}: ${fa.gesamtVerguetungMonatFormatted} (${fa.anzahlFahrttage} Tage, ${fa.kostenProKmFormatted})',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],

            // Aufschlüsselung nach Fahrstrecken-Teilzeiträumen innerhalb des Monats
            if (activeAbrechnung.hatMehrereTeilzeitraeume) ...[
              const SizedBox(height: 14),
              Text(
                'Teilzeiträume im Monat (${activeAbrechnung.teilzeitraeume.length} verschiedene Fahrstrecken):',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              ...activeAbrechnung.teilzeitraeume.map((tz) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${tz.zeitraumVon} – ${tz.zeitraumBis}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          if (tz.grund.isNotEmpty)
                            Text(
                              '(${tz.grund})',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Fahrer: ${tz.fahrerName} • ${tz.anzahlFahrttage} Fahrttage • '
                        '${tz.verguetungFahrerProTagFormatted}/Tag → ${tz.gesamtKostenFormatted}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],

            // Aufteilung auf die Mitfahrenden
            const SizedBox(height: 16),
            Text(
              'Aufteilung der Gesamtkosten auf die Mitfahrenden (${activeAbrechnung.monatFormatted}):',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            if (activeAbrechnung.mitfahrerAufteilung.isEmpty)
              Text(
                'Keine Mitfahrer in dieser Fahrgemeinschaft ausgewählt.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              ...activeAbrechnung.mitfahrerAufteilung.map((anteil) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: theme.colorScheme.tertiaryContainer,
                        foregroundColor: theme.colorScheme.onTertiaryContainer,
                        child: Text(
                          '${anteil.reihenfolge}.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${anteil.reihenfolge}. Mitfahrer: ${anteil.mitfahrerName}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Pro Fahrttag (Hin- & Rückfahrt): ${anteil.kostenProTagFormatted} × ${anteil.anzahlFahrttage} Fahrttage',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          anteil.gesamtKostenMonatFormatted,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),

            // Strecken-Details ab dem 1. Mitfahrer
            if (activeAbrechnung.streckenDetails.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Berechnung pro Teilstrecke (ab dem 1. Mitfahrer inkl. Hin- und Rückfahrt):',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              ...activeAbrechnung.streckenDetails.map((s) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: 0.7),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Strecke ${s.streckeNr}'
                        '${activeAbrechnung.hatMehrereTeilzeitraeume && s.zeitraumVon.isNotEmpty ? " (${s.zeitraumVon}–${s.zeitraumBis}, ${s.anzahlFahrttage} T.)" : ""}'
                        ': Von ${s.vonPersonName} → ${s.nachIstArbeitsplatz ? "Arbeitsplatz" : s.nachLabel} (${s.entfernungFormatted})',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Fahrer-Vergütung: ${s.kostenProKm.toStringAsFixed(2).replaceAll('.', ',')} €/km × ${s.entfernungFormatted} × 2 (Hin/Rück) = ${s.verguetungFahrerTagFormatted}/Tag (${s.verguetungFahrerMonatFormatted})',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        'Aufgeteilt auf ${s.anzahlMitfahrende} Mitfahrende (${s.mitfahrendeNamen.join(", ")}): '
                        'je ${s.kostenProMitfahrerTagFormatted}/Tag (${s.kostenProMitfahrerMonatFormatted}/Monat)',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );
  }
}
