import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/fahrgemeinschaft.dart';
import '../../models/person.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fahrgemeinschaft_provider.dart';
import '../../providers/person_provider.dart';
import 'fahrgemeinschaft_dialog.dart';

class FahrgemeinschaftenListView extends StatefulWidget {
  const FahrgemeinschaftenListView({super.key});

  @override
  State<FahrgemeinschaftenListView> createState() =>
      _FahrgemeinschaftenListViewState();
}

class _FahrgemeinschaftenListViewState
    extends State<FahrgemeinschaftenListView> {
  final _searchController = TextEditingController();
  late final TextEditingController _monatController;
  final Map<String, TextEditingController> _cardMonatControllers = {};
  final Map<String, String> _selectedCardMonat = {};

  @override
  void initState() {
    super.initState();
    final initialMonat = Fahrgemeinschaft.formatMonatJahrDisplay(
      context.read<FahrgemeinschaftProvider>().abrechnungsMonat,
    );
    _monatController = TextEditingController(text: initialMonat);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final currentUser = context.read<AuthProvider>().currentUser;
      final allePersonen = context.read<PersonProvider>().persons;
      if (allePersonen.isNotEmpty) {
        context.read<FahrgemeinschaftProvider>().ensureRoutesCalculatedForAll(
              currentUser: currentUser,
              allePersonen: allePersonen,
            );
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _monatController.dispose();
    for (final c in _cardMonatControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _getCardMonatController(
      Fahrgemeinschaft fg, String defaultMonat) {
    final formatted = Fahrgemeinschaft.formatMonatJahrDisplay(defaultMonat);
    return _cardMonatControllers.putIfAbsent(
      fg.id,
      () => TextEditingController(text: formatted),
    );
  }

  void _shiftGlobalMonth(int deltaMonths, List<Person> allePersonen) {
    final parsed = Fahrgemeinschaft.parseMonatJahr(_monatController.text) ??
        Fahrgemeinschaft.lastCompletedMonatJahrTuple();
    final shifted = DateTime(parsed.jahr, parsed.monat + deltaMonths, 1);
    final formatted =
        Fahrgemeinschaft.formatMonatJahr(shifted.month, shifted.year);
    setState(() {
      _monatController.text = formatted;
      for (final entry in _cardMonatControllers.entries) {
        entry.value.text = formatted;
        _selectedCardMonat[entry.key] = formatted;
      }
    });
    context.read<FahrgemeinschaftProvider>().setAbrechnungsMonat(formatted);
    // Automatische Berechnung nur für vollständig in der Vergangenheit liegende Monate;
    // laufende oder zukünftige Monate werden über "Alle abrechnen" / "Abrechnen" manuell angestoßen.
    if (Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(
        shifted.month, shifted.year)) {
      _calculateAbrechnungForAll(
        allePersonen,
        customMonat: formatted,
        isManual: false,
      );
    }
  }

  Future<void> _calculateAbrechnungForSingle(
    Fahrgemeinschaft fg,
    List<Person> allePersonen, {
    String? customMonat,
  }) async {
    final rawMonat = (customMonat ??
            _cardMonatControllers[fg.id]?.text ??
            _monatController.text)
        .trim();
    final parsed = Fahrgemeinschaft.parseMonatJahr(rawMonat);
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Bitte geben Sie den abzurechnenden Monat in der Notation MM/JJJJ an (z. B. 10/2026).',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final formattedMonat =
        Fahrgemeinschaft.formatMonatJahr(parsed.monat, parsed.jahr);
    final isPastCompleted = Fahrgemeinschaft.isMonatVollstaendigInVergangenheit(
      parsed.monat,
      parsed.jahr,
    );
    final isInValidityRange = fg.isMonatInGueltigkeitszeitraum(
      parsed.monat,
      parsed.jahr,
    );

    if (!isPastCompleted && !isInValidityRange) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Monatsabrechnung für $formattedMonat nicht möglich: Der Monat liegt ganz oder teilweise in der Zukunft und außerhalb des Gültigkeitszeitraums (${fg.zeitraumFormatted}).',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    _cardMonatControllers[fg.id]?.text = formattedMonat;
    setState(() {
      _selectedCardMonat[fg.id] = formattedMonat;
    });

    final currentUser = context.read<AuthProvider>().currentUser;
    final fgProvider = context.read<FahrgemeinschaftProvider>();
    final updated = await fgProvider.calculateAbrechnungForFahrgemeinschaft(
      currentUser: currentUser,
      fahrgemeinschaft: fg,
      allePersonen: allePersonen,
      monat: formattedMonat,
      persist: true,
      isManual: true,
    );

    if (!mounted) return;
    if (updated != null) {
      final abr = updated.getAbrechnungForMonat(formattedMonat);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Monatsabrechnung $formattedMonat für Fahrgemeinschaft (${fg.zeitraumFormatted}) erstellt: '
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

  Future<void> _calculateAbrechnungForAll(
    List<Person> allePersonen, {
    String? customMonat,
    bool isManual = true,
  }) async {
    final rawMonat = (customMonat ?? _monatController.text).trim();
    final parsed = Fahrgemeinschaft.parseMonatJahr(rawMonat);
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Bitte geben Sie den abzurechnenden Monat in der Notation MM/JJJJ an (z. B. 10/2026).',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final formattedMonat =
        Fahrgemeinschaft.formatMonatJahr(parsed.monat, parsed.jahr);
    setState(() {
      _monatController.text = formattedMonat;
      for (final entry in _cardMonatControllers.entries) {
        entry.value.text = formattedMonat;
        _selectedCardMonat[entry.key] = formattedMonat;
      }
    });

    final currentUser = context.read<AuthProvider>().currentUser;
    final fgProvider = context.read<FahrgemeinschaftProvider>();
    final ok = await fgProvider.calculateAbrechnungForAllFahrgemeinschaften(
      currentUser: currentUser,
      allePersonen: allePersonen,
      monat: formattedMonat,
      isManual: isManual,
    );

    if (!mounted) return;
    if (ok && isManual) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Monatsabrechnung ($formattedMonat) für alle gültigen Fahrgemeinschaften erfolgreich berechnet und gespeichert.',
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (!ok && fgProvider.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(fgProvider.errorMessage!),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openDialog({Fahrgemeinschaft? fg, bool readOnly = false}) {
    showDialog(
      context: context,
      builder: (_) => FahrgemeinschaftDialog(
        existingFahrgemeinschaft: fg,
        initialReadOnly: readOnly,
      ),
    );
  }

  Future<void> _calculateRouteForSingle(
    Fahrgemeinschaft fg,
    List<Person> allePersonen,
  ) async {
    final currentUser = context.read<AuthProvider>().currentUser;
    final fgProvider = context.read<FahrgemeinschaftProvider>();
    final updated = await fgProvider.calculateRouteForFahrgemeinschaft(
      currentUser: currentUser,
      fahrgemeinschaft: fg,
      allePersonen: allePersonen,
      persist: true,
    );
    if (!mounted) return;
    if (updated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Optimale Reihenfolge & Route für Fahrgemeinschaft (${fg.zeitraumFormatted}) berechnet.',
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _calculateRoutesForAll(List<Person> allePersonen) async {
    final currentUser = context.read<AuthProvider>().currentUser;
    final fgProvider = context.read<FahrgemeinschaftProvider>();
    await fgProvider.calculateRoutesForAllFahrgemeinschaften(
      currentUser: currentUser,
      allePersonen: allePersonen,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Optimale Mitfahrer-Reihenfolge, Kilometer und Zeitdauer für alle Fahrgemeinschaften aktualisiert.',
        ),
        backgroundColor: Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmDelete(Fahrgemeinschaft fg) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Fahrgemeinschaft löschen'),
        content: Text(
          'Möchten Sie die Fahrgemeinschaft (${fg.zeitraumFormatted}) wirklich löschen?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final currentUser = context.read<AuthProvider>().currentUser;
      if (currentUser != null) {
        await context.read<FahrgemeinschaftProvider>().deleteFahrgemeinschaft(
              currentUser: currentUser,
              id: fg.id,
            );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fgProvider = context.watch<FahrgemeinschaftProvider>();
    final personProvider = context.watch<PersonProvider>();
    final allePersonen = personProvider.persons;
    final list = fgProvider.getFilteredFahrgemeinschaften(allePersonen);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Obere Aktionskarte für Fahrgemeinschaften
        Card(
          elevation: 0,
          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
                color: theme.colorScheme.primary.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      child: const Icon(Icons.groups, size: 26),
                    ),
                    const SizedBox(width: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Fahrgemeinschaften verwalten',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Zeitraum, 1 Fahrer & beliebig viele Mitfahrer inkl. optimaler Abhol-Reihenfolge, Kilometer und Zeitdauer (Google Maps).',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (fgProvider.fahrgemeinschaften.isNotEmpty)
                      OutlinedButton.icon(
                        icon: fgProvider.isCalculatingRoutes
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.alt_route, size: 18),
                        label: Text(
                          fgProvider.isCalculatingRoutes
                              ? 'Berechne...'
                              : 'Alle Routen berechnen',
                        ),
                        onPressed: fgProvider.isCalculatingRoutes
                            ? null
                            : () => _calculateRoutesForAll(allePersonen),
                      ),
                    FilledButton.icon(
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Neu anlegen'),
                      onPressed: () => _openDialog(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Monatsabrechnung für alle Fahrgemeinschaften (MM/JJJJ)
        _buildGlobalAbrechnungCard(theme, fgProvider, allePersonen),

        const SizedBox(height: 16),

        // Suchfeld
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText:
                'Fahrgemeinschaften durchsuchen (Datum, Fahrer, Mitfahrer, Kfz, Kennzeichen)...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      fgProvider.setSearchQuery('');
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.4),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
          onChanged: (val) {
            fgProvider.setSearchQuery(val);
            setState(() {});
          },
        ),

        const SizedBox(height: 16),

        // Kopfzeile Liste
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Alle Fahrgemeinschaften (${list.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Klicken für Dialog "Fahrgemeinschaft"',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (fgProvider.isLoading && list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(
                  fgProvider.searchQuery.isNotEmpty
                      ? Icons.search_off
                      : Icons.groups_outlined,
                  size: 64,
                  color: theme.colorScheme.outline,
                ),
                const SizedBox(height: 16),
                Text(
                  fgProvider.searchQuery.isNotEmpty
                      ? 'Keine Fahrgemeinschaften für diesen Suchbegriff gefunden.'
                      : 'Noch keine Fahrgemeinschaften vorhanden.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          ...list.map(
            (fg) =>
                _buildFahrgemeinschaftCard(theme, fg, allePersonen, fgProvider),
          ),
      ],
    );
  }

  Widget _buildGlobalAbrechnungCard(
    ThemeData theme,
    FahrgemeinschaftProvider fgProvider,
    List<Person> allePersonen,
  ) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: theme.colorScheme.secondary.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: theme.colorScheme.secondary,
                  foregroundColor: theme.colorScheme.onSecondary,
                  child: const Icon(Icons.receipt_long, size: 22),
                ),
                const SizedBox(width: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monatsabrechnung für alle Fahrgemeinschaften',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Ermittelt pro Monat (MM/JJJJ) die Vergütung des Fahrers (Mo–Fr ohne Feiertage, Hin- & Rückfahrt) und teilt die Kosten auf die Mitfahrenden auf.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton.outlined(
                  icon: const Icon(Icons.chevron_left, size: 18),
                  tooltip: 'Vorheriger Monat',
                  visualDensity: VisualDensity.compact,
                  onPressed: fgProvider.isCalculatingAbrechnungen
                      ? null
                      : () => _shiftGlobalMonth(-1, allePersonen),
                ),
                SizedBox(
                  width: 145,
                  child: TextField(
                    controller: _monatController,
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      labelText: 'Monat (MM/JJJJ)',
                      hintText: 'MM/JJJJ',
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
                    onSubmitted: (_) =>
                        _calculateAbrechnungForAll(allePersonen),
                  ),
                ),
                IconButton.outlined(
                  icon: const Icon(Icons.chevron_right, size: 18),
                  tooltip: 'Nächster Monat',
                  visualDensity: VisualDensity.compact,
                  onPressed: fgProvider.isCalculatingAbrechnungen
                      ? null
                      : () => _shiftGlobalMonth(1, allePersonen),
                ),
                FilledButton.tonalIcon(
                  icon: fgProvider.isCalculatingAbrechnungen
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.calculate_outlined, size: 18),
                  label: Text(
                    fgProvider.isCalculatingAbrechnungen
                        ? 'Rechne ab...'
                        : 'Alle abrechnen',
                  ),
                  onPressed: fgProvider.isCalculatingAbrechnungen
                      ? null
                      : () => _calculateAbrechnungForAll(allePersonen),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFahrgemeinschaftCard(
    ThemeData theme,
    Fahrgemeinschaft fg,
    List<Person> allePersonen,
    FahrgemeinschaftProvider fgProvider,
  ) {
    final fahrer = fg.getFahrer(allePersonen);
    final mitfahrerList = fg.getMitfahrer(allePersonen);
    final teilnehmerList = fg.getTeilnehmer(allePersonen);
    final isCalculatingThis = fgProvider.isCalculatingFor(fg.id);
    final isCalculatingAbrechnungThis =
        fgProvider.isCalculatingAbrechnungFor(fg.id);
    final activeMonat = Fahrgemeinschaft.formatMonatJahrDisplay(
      _selectedCardMonat[fg.id] ?? fgProvider.abrechnungsMonat,
    );
    final cardMonatCtrl = _getCardMonatController(fg, activeMonat);
    final isActivePastCompleted =
        Fahrgemeinschaft.isMonatStringVollstaendigInVergangenheit(activeMonat);
    final isActiveInValidityRange =
        fg.isMonatStringInGueltigkeitszeitraum(activeMonat);
    final savedAbrechnung = fg.getAbrechnungForMonat(activeMonat);
    final abrechnung = savedAbrechnung ??
        ((isActivePastCompleted &&
                isActiveInValidityRange &&
                allePersonen.isNotEmpty)
            ? fg.calculateMonatsAbrechnung(
                monat: activeMonat,
                allePersonen: allePersonen,
              )
            : null);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openDialog(fg: fg, readOnly: true),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Zeitraum & Teilnehmeranzahl
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                    child: const Icon(Icons.date_range),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Fahrgemeinschaft: ${fg.zeitraumFormatted}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Datum von: ${fg.datumVonFormatted} • Datum bis: ${fg.datumBisFormatted}'
                          '${fg.fahrstrecken.length > 1 ? " • ${fg.fahrstrecken.length} Fahrstrecken-Zeiträume" : ""}'
                          '${fg.hatMehrereFahrer ? " • Fahrerwechsel" : ""}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${teilnehmerList.length} Teilnehmer (1 Fahrer, ${mitfahrerList.length} Mitfahrer)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Fahrer & Kfz-Kurzinfo
              if (fahrer != null)
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer
                            .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.directions_car,
                            size: 14,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Fahrer: ${fahrer.fullName}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (fahrer.kfzMarke.isNotEmpty ||
                        fahrer.kfzTyp.isNotEmpty ||
                        fahrer.kfzZusatz.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.commute_outlined,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            [
                              if (fahrer.kfzMarke.isNotEmpty) fahrer.kfzMarke,
                              if (fahrer.kfzTyp.isNotEmpty) fahrer.kfzTyp,
                              if (fahrer.kfzZusatz.isNotEmpty) fahrer.kfzZusatz,
                            ].join(' '),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    if (fahrer.kennzeichen.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.pin_outlined,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(fahrer.kennzeichen,
                              style: theme.textTheme.bodyMedium),
                        ],
                      ),
                    if (fahrer.kostenProKm > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.euro_outlined,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${fahrer.kostenProKm.toStringAsFixed(2).replaceAll('.', ',')} €/km',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                  ],
                ),

              // Mitfahrer in der ermittelten Abhol-Reihenfolge inkl. Kilometer & Zeitdauer
              if (mitfahrerList.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: List.generate(mitfahrerList.length, (index) {
                    final m = mitfahrerList[index];
                    final pos = index + 1;
                    final routeInfo = fg.getRouteInfoForMitfahrer(m.id);
                    final routeSuffix = routeInfo != null
                        ? ' (${routeInfo.entfernungFormatted} • ${routeInfo.zeitdauerFormatted})'
                        : '';
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.tertiaryContainer
                            .withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_seat,
                            size: 14,
                            color: theme.colorScheme.tertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$pos. Mitfahrer: ${m.fullName}$routeSuffix',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onTertiaryContainer,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ],

              // Monatsabrechnung (Gesamtkosten für Fahrer & Aufteilung auf Mitfahrende)
              const SizedBox(height: 12),
              _buildCardAbrechnungSection(
                theme: theme,
                fg: fg,
                allePersonen: allePersonen,
                abrechnung: abrechnung,
                cardMonatCtrl: cardMonatCtrl,
                isCalculatingAbrechnungThis: isCalculatingAbrechnungThis,
              ),

              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Löschen'),
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    onPressed: () => _confirmDelete(fg),
                  ),
                  OutlinedButton.icon(
                    icon: isCalculatingThis
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.alt_route, size: 16),
                    label: Text(
                      isCalculatingThis ? 'Berechne...' : 'Route berechnen',
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: isCalculatingThis
                        ? null
                        : () => _calculateRouteForSingle(fg, allePersonen),
                  ),
                  OutlinedButton.icon(
                    icon: isCalculatingAbrechnungThis
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.calculate_outlined, size: 16),
                    label: Text(
                      isCalculatingAbrechnungThis
                          ? 'Rechne ab...'
                          : 'Abrechnen',
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: isCalculatingAbrechnungThis
                        ? null
                        : () => _calculateAbrechnungForSingle(fg, allePersonen),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.info_outline, size: 16),
                    label: const Text('Dialog öffnen'),
                    onPressed: () => _openDialog(fg: fg, readOnly: true),
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Bearbeiten'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _openDialog(fg: fg, readOnly: false),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Anzeige der abgelegten Monatsabrechnung (Gesamtkosten & Aufteilung auf Mitfahrende)
  /// inklusive Eingabefeld für den Monat (MM/JJJJ) und Abrechnungs-Button pro Fahrgemeinschaft.
  Widget _buildCardAbrechnungSection({
    required ThemeData theme,
    required Fahrgemeinschaft fg,
    required List<Person> allePersonen,
    required MonatsAbrechnung? abrechnung,
    required TextEditingController cardMonatCtrl,
    required bool isCalculatingAbrechnungThis,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.secondary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 18,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Monatsabrechnung (${abrechnung?.monatFormatted ?? Fahrgemeinschaft.formatMonatJahrDisplay(cardMonatCtrl.text)})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 115,
                    child: TextField(
                      controller: cardMonatCtrl,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: InputDecoration(
                        labelText: 'MM/JJJJ',
                        hintText: '11/2026',
                        isDense: true,
                        filled: true,
                        fillColor: theme.colorScheme.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onSubmitted: (val) => _calculateAbrechnungForSingle(
                        fg,
                        allePersonen,
                        customMonat: val,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    icon: isCalculatingAbrechnungThis
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.calculate_outlined, size: 16),
                    label: const Text('Abrechnen'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: isCalculatingAbrechnungThis
                        ? null
                        : () => _calculateAbrechnungForSingle(
                              fg,
                              allePersonen,
                              customMonat: cardMonatCtrl.text,
                            ),
                  ),
                ],
              ),
            ],
          ),

          // Gespeicherte Abrechnungsmonate als Schnellwahl-Chips
          if (fg.monatsAbrechnungen.length > 1 ||
              (fg.monatsAbrechnungen.isNotEmpty && abrechnung == null)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: fg.monatsAbrechnungen.map((saved) {
                final savedMonat = saved.monatFormatted;
                final isSelected =
                    savedMonat == (abrechnung?.monatFormatted ?? '');
                return ChoiceChip(
                  label: Text(
                    '$savedMonat: ${saved.gesamtKostenFormatted}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: isSelected,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) {
                    setState(() {
                      _selectedCardMonat[fg.id] = savedMonat;
                      cardMonatCtrl.text = savedMonat;
                    });
                  },
                );
              }).toList(),
            ),
          ],

          if (abrechnung == null) ...[
            const SizedBox(height: 8),
            Builder(
              builder: (_) {
                final displayMonat = Fahrgemeinschaft.formatMonatJahrDisplay(
                  cardMonatCtrl.text,
                );
                final isPast =
                    Fahrgemeinschaft.isMonatStringVollstaendigInVergangenheit(
                  displayMonat,
                );
                final isInRange =
                    fg.isMonatStringInGueltigkeitszeitraum(displayMonat);
                final msg = !isPast && isInRange
                    ? 'Für $displayMonat liegt noch keine automatische Monatsabrechnung vor (Monat nicht abgeschlossen). Manuell über „Abrechnen“ anstoßbar.'
                    : (!isInRange
                        ? 'Für $displayMonat liegt keine Monatsabrechnung vor (außerhalb des Gültigkeitszeitraums ${fg.zeitraumFormatted}).'
                        : 'Für $displayMonat liegt noch keine Monatsabrechnung vor.');
                return Text(
                  msg,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                );
              },
            ),
          ],

          if (abrechnung != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.payments_outlined,
                        size: 15,
                        color: theme.colorScheme.onPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Gesamtkosten (Vergütung Fahrer): ${abrechnung.gesamtKostenFormatted}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${abrechnung.anzahlFahrttage} Fahrttage (Mo–Fr, ohne Feiertage)'
                  '${abrechnung.anzahlFeiertageWerktags > 0 ? " • ${abrechnung.anzahlFeiertageWerktags} Feiertag(e) abgezogen" : ""}'
                  ' • ${abrechnung.verguetungFahrerProTagFormatted}/Tag (Hin- & Rückfahrt)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            if (abrechnung.mitfahrerAufteilung.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Aufteilung auf die Mitfahrenden (${abrechnung.monatFormatted}):',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: abrechnung.mitfahrerAufteilung.map((anteil) {
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 14,
                          color: theme.colorScheme.secondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${anteil.reihenfolge}. ${anteil.mitfahrerName}: ',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          anteil.gesamtKostenMonatFormatted,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Text(
                          ' (${anteil.anzahlFahrttage} T., ${anteil.kostenProTagFormatted}/Tag)',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
