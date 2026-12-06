import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/person.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fahrgemeinschaft_provider.dart';
import '../../providers/person_provider.dart';

class PersonEditScreen extends StatefulWidget {
  final Person? existingPerson;

  const PersonEditScreen({super.key, this.existingPerson});

  @override
  State<PersonEditScreen> createState() => _PersonEditScreenState();
}

class _PersonEditScreenState extends State<PersonEditScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _vornameController;
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _telefonController;
  late TextEditingController _adresseController;
  late TextEditingController _arbeitsplatzAdresseController;
  late TextEditingController _entfernungController;
  late TextEditingController _adresseGueltigAbController;
  late TextEditingController _kfzMarkeController;
  late TextEditingController _kfzTypController;
  late TextEditingController _kfzZusatzController;
  late TextEditingController _kfzBaujahrController;
  late TextEditingController _kennzeichenController;
  late TextEditingController _anzahlMitfahrerController;
  late TextEditingController _kostenProKmController;
  String? _selectedGeschlecht;
  bool _istFahrer = false;
  bool _istMitfahrer = false;
  List<PersonAdresseZeitraum> _adressen = [];
  bool _adressenManuellBearbeitet = false;

  Timer? _distanceDebounce;
  bool _isCalculatingDistance = false;
  String _lastCalculatedWohnort = '';
  String _lastCalculatedArbeitsplatz = '';
  String _initialWohnort = '';
  String _initialArbeitsplatz = '';

  bool get isEditing => widget.existingPerson != null;

  bool get _hasMainAddressChanged =>
      isEditing &&
      (_adresseController.text.trim().toLowerCase() !=
              _initialWohnort.toLowerCase() ||
          _arbeitsplatzAdresseController.text.trim().toLowerCase() !=
              _initialArbeitsplatz.toLowerCase());

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final currentUser = auth.currentUser!;

    final p = widget.existingPerson;
    _vornameController = TextEditingController(text: p?.vorname ?? '');
    _nameController = TextEditingController(text: p?.name ?? '');
    // Bei neuem Datensatz standardmäßig die E-Mail des Benutzerkontos vorschlagen
    _emailController =
        TextEditingController(text: p?.email ?? currentUser.email);
    _telefonController = TextEditingController(text: p?.telefonnummer ?? '');
    _adresseController = TextEditingController(text: p?.adresse ?? '');
    _arbeitsplatzAdresseController =
        TextEditingController(text: p?.arbeitsplatzAdresse ?? '');
    final now = DateTime.now();
    _adresseGueltigAbController = TextEditingController(
      text: PersonAdresseZeitraum.formatDate(now),
    );
    _entfernungController = TextEditingController(
      text: p != null && p.entfernungWohnortArbeitsplatz > 0
          ? (p.entfernungWohnortArbeitsplatz ==
                  p.entfernungWohnortArbeitsplatz.roundToDouble()
              ? p.entfernungWohnortArbeitsplatz.toInt().toString()
              : p.entfernungWohnortArbeitsplatz
                  .toStringAsFixed(1)
                  .replaceAll('.', ','))
          : '',
    );
    _lastCalculatedWohnort = (p?.adresse ?? '').trim();
    _lastCalculatedArbeitsplatz = (p?.arbeitsplatzAdresse ?? '').trim();
    _initialWohnort = _lastCalculatedWohnort;
    _initialArbeitsplatz = _lastCalculatedArbeitsplatz;
    _adressen =
        p != null ? List<PersonAdresseZeitraum>.from(p.effektiveAdressen) : [];

    _adresseController.addListener(_onAddressFieldChanged);
    _arbeitsplatzAdresseController.addListener(_onAddressFieldChanged);

    _kfzMarkeController = TextEditingController(text: p?.kfzMarke ?? '');
    _kfzTypController = TextEditingController(text: p?.kfzTyp ?? '');
    _kfzZusatzController = TextEditingController(text: p?.kfzZusatz ?? '');
    _kfzBaujahrController = TextEditingController(text: p?.kfzBaujahr ?? '');
    _kennzeichenController = TextEditingController(text: p?.kennzeichen ?? '');
    _anzahlMitfahrerController = TextEditingController(
      text: p != null && p.anzahlMitfahrer > 0
          ? p.anzahlMitfahrer.toString()
          : '0',
    );
    _kostenProKmController = TextEditingController(
      text: p != null && p.kostenProKm > 0
          ? p.kostenProKm.toStringAsFixed(2).replaceAll('.', ',')
          : '',
    );
    _istFahrer = p?.istFahrer ?? false;
    _istMitfahrer = p?.istMitfahrer ?? false;
    if (p != null &&
        p.geschlecht.isNotEmpty &&
        Person.geschlechtOptionen.contains(p.geschlecht)) {
      _selectedGeschlecht = p.geschlecht;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context
          .read<PersonProvider>()
          .ensureMissingDistancesOnDialogStart(currentUser);
      if (!mounted) return;
      if (_entfernungController.text.trim().isEmpty &&
          _adresseController.text.trim().isNotEmpty &&
          _arbeitsplatzAdresseController.text.trim().isNotEmpty) {
        await _recalculateDistance(force: true);
      }
    });
  }

  void _onAddressFieldChanged() {
    if (mounted) {
      setState(() {});
    }
    final wohnort = _adresseController.text.trim();
    final arbeitsplatz = _arbeitsplatzAdresseController.text.trim();
    if (wohnort.toLowerCase() == _lastCalculatedWohnort.toLowerCase() &&
        arbeitsplatz.toLowerCase() ==
            _lastCalculatedArbeitsplatz.toLowerCase()) {
      return;
    }
    _distanceDebounce?.cancel();
    _distanceDebounce = Timer(const Duration(milliseconds: 650), () {
      if (mounted) {
        _recalculateDistance();
      }
    });
  }

  Future<void> _recalculateDistance({bool force = false}) async {
    final wohnort = _adresseController.text.trim();
    final arbeitsplatz = _arbeitsplatzAdresseController.text.trim();

    if (wohnort.isEmpty || arbeitsplatz.isEmpty) {
      if (wohnort.toLowerCase() != _lastCalculatedWohnort.toLowerCase() ||
          arbeitsplatz.toLowerCase() !=
              _lastCalculatedArbeitsplatz.toLowerCase()) {
        _lastCalculatedWohnort = wohnort;
        _lastCalculatedArbeitsplatz = arbeitsplatz;
        if (mounted) {
          setState(() {
            _entfernungController.text = '';
          });
        }
      }
      return;
    }

    if (!force &&
        wohnort.toLowerCase() == _lastCalculatedWohnort.toLowerCase() &&
        arbeitsplatz.toLowerCase() ==
            _lastCalculatedArbeitsplatz.toLowerCase()) {
      return;
    }

    setState(() {
      _isCalculatingDistance = true;
    });

    final currentUser = context.read<AuthProvider>().currentUser;
    final km = await context.read<PersonProvider>().calculateDrivingDistanceKm(
          currentUser: currentUser,
          wohnortAdresse: wohnort,
          arbeitsplatzAdresse: arbeitsplatz,
        );

    if (!mounted) return;

    _lastCalculatedWohnort = wohnort;
    _lastCalculatedArbeitsplatz = arbeitsplatz;

    setState(() {
      _isCalculatingDistance = false;
      if (km > 0) {
        _entfernungController.text = km == km.roundToDouble()
            ? km.toInt().toString()
            : km.toStringAsFixed(1).replaceAll('.', ',');
      } else {
        _entfernungController.text = '';
      }
    });
  }

  @override
  void dispose() {
    _distanceDebounce?.cancel();
    _adresseController.removeListener(_onAddressFieldChanged);
    _arbeitsplatzAdresseController.removeListener(_onAddressFieldChanged);
    _vornameController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _telefonController.dispose();
    _adresseController.dispose();
    _arbeitsplatzAdresseController.dispose();
    _entfernungController.dispose();
    _adresseGueltigAbController.dispose();
    _kfzMarkeController.dispose();
    _kfzTypController.dispose();
    _kfzZusatzController.dispose();
    _kfzBaujahrController.dispose();
    _kennzeichenController.dispose();
    _anzahlMitfahrerController.dispose();
    _kostenProKmController.dispose();
    super.dispose();
  }

  void _save(AppUser currentUser) async {
    if (!_formKey.currentState!.validate()) return;

    _distanceDebounce?.cancel();
    final currentWohnort = _adresseController.text.trim();
    final currentArbeitsplatz = _arbeitsplatzAdresseController.text.trim();
    final addressChanged =
        currentWohnort.toLowerCase() != _lastCalculatedWohnort.toLowerCase() ||
            currentArbeitsplatz.toLowerCase() !=
                _lastCalculatedArbeitsplatz.toLowerCase();
    final currentEntfernungVal = double.tryParse(
            _entfernungController.text.trim().replaceAll(',', '.')) ??
        0.0;

    if (currentWohnort.isNotEmpty &&
        currentArbeitsplatz.isNotEmpty &&
        (addressChanged || currentEntfernungVal <= 0)) {
      await _recalculateDistance(force: true);
    }

    if (!mounted) return;

    final provider = context.read<PersonProvider>();
    final parsedEntfernung = double.tryParse(
            _entfernungController.text.trim().replaceAll(',', '.')) ??
        0.0;
    final parsedMitfahrer =
        int.tryParse(_anzahlMitfahrerController.text.trim()) ?? 0;
    final parsedKostenProKm = double.tryParse(
            _kostenProKmController.text.trim().replaceAll(',', '.')) ??
        0.0;
    bool success;

    if (isEditing) {
      // Sicherheits-Check auf Client-Ebene vor dem Absenden
      final p = widget.existingPerson!;
      final isOwner =
          p.userEmail.toLowerCase() == currentUser.email.toLowerCase() ||
              p.userId == currentUser.id;
      if (!isOwner) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Fehler: Sie dürfen nur Ihren eigenen Personendatensatz bearbeiten!'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      success = await provider.updateMyPerson(
        currentUser: currentUser,
        id: p.id,
        name: _nameController.text.trim(),
        vorname: _vornameController.text.trim(),
        geschlecht: _selectedGeschlecht ?? '',
        email: _emailController.text.trim(),
        telefonnummer: _telefonController.text.trim(),
        adresse: _adresseController.text.trim(),
        arbeitsplatzAdresse: _arbeitsplatzAdresseController.text.trim(),
        entfernungWohnortArbeitsplatz:
            parsedEntfernung < 0 ? 0.0 : parsedEntfernung,
        adressen: _adressenManuellBearbeitet ? _adressen : null,
        adresseGueltigAb:
            (!_adressenManuellBearbeitet && _hasMainAddressChanged)
                ? _adresseGueltigAbController.text.trim()
                : null,
        kfzMarke: _kfzMarkeController.text.trim(),
        kfzTyp: _kfzTypController.text.trim(),
        kfzZusatz: _kfzZusatzController.text.trim(),
        kfzBaujahr: _kfzBaujahrController.text.trim(),
        kennzeichen: _kennzeichenController.text.trim(),
        anzahlMitfahrer: parsedMitfahrer < 0 ? 0 : parsedMitfahrer,
        kostenProKm: parsedKostenProKm < 0 ? 0.0 : parsedKostenProKm,
        istFahrer: _istFahrer,
        istMitfahrer: _istMitfahrer,
      );
    } else {
      success = await provider.createMyPerson(
        currentUser: currentUser,
        name: _nameController.text.trim(),
        vorname: _vornameController.text.trim(),
        geschlecht: _selectedGeschlecht ?? '',
        email: _emailController.text.trim(),
        telefonnummer: _telefonController.text.trim(),
        adresse: _adresseController.text.trim(),
        arbeitsplatzAdresse: _arbeitsplatzAdresseController.text.trim(),
        entfernungWohnortArbeitsplatz:
            parsedEntfernung < 0 ? 0.0 : parsedEntfernung,
        adressen: _adressenManuellBearbeitet ? _adressen : null,
        kfzMarke: _kfzMarkeController.text.trim(),
        kfzTyp: _kfzTypController.text.trim(),
        kfzZusatz: _kfzZusatzController.text.trim(),
        kfzBaujahr: _kfzBaujahrController.text.trim(),
        kennzeichen: _kennzeichenController.text.trim(),
        anzahlMitfahrer: parsedMitfahrer < 0 ? 0 : parsedMitfahrer,
        kostenProKm: parsedKostenProKm < 0 ? 0.0 : parsedKostenProKm,
        istFahrer: _istFahrer,
        istMitfahrer: _istMitfahrer,
      );
    }

    if (!mounted) return;

    if (success) {
      // Selektiv nur die betroffenen Fahrgemeinschaften & betroffenen Fahrstreckenzeiträume
      // (sowie deren Monatsabrechnungen) aktualisieren
      final editedPersonId = widget.existingPerson?.id;
      if (editedPersonId != null && editedPersonId.isNotEmpty) {
        await context
            .read<FahrgemeinschaftProvider>()
            .recalculateForChangedPerson(
              currentUser: currentUser,
              personId: editedPersonId,
              allePersonen: provider.persons,
            );
      } else {
        await context
            .read<FahrgemeinschaftProvider>()
            .calculateRoutesForAllFahrgemeinschaften(
              currentUser: currentUser,
              allePersonen: provider.persons,
            );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing
                ? 'Personendatensatz erfolgreich aktualisiert.'
                : 'Personendatensatz erfolgreich angelegt.',
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Speichern fehlgeschlagen.'),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final personProvider = context.watch<PersonProvider>();
    final currentUser = auth.currentUser;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Nicht angemeldet.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Datensatz bearbeiten' : 'Datensatz anlegen'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hinweiskarte
                  Card(
                    elevation: 0,
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.2)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(Icons.shield_outlined,
                              color: theme.colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              isEditing
                                  ? 'Sie bearbeiten Ihren eigenen Personendatensatz (Konto: ${currentUser.email}).'
                                  : 'Sie legen Ihren persönlichen Datensatz an. Dieser ist mit Ihrem Benutzerkonto verknüpft.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Vorname & Name (responsive Reihe oder Spalte)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth > 450) {
                        return Row(
                          children: [
                            Expanded(child: _buildVornameField()),
                            const SizedBox(width: 16),
                            Expanded(child: _buildNameField()),
                          ],
                        );
                      } else {
                        return Column(
                          children: [
                            _buildVornameField(),
                            const SizedBox(height: 16),
                            _buildNameField(),
                          ],
                        );
                      }
                    },
                  ),

                  const SizedBox(height: 16),
                  _buildGeschlechtField(),

                  const SizedBox(height: 16),
                  _buildEmailField(),

                  const SizedBox(height: 16),
                  _buildTelefonField(),

                  const SizedBox(height: 16),
                  _buildAdresseField(),

                  const SizedBox(height: 16),
                  _buildArbeitsplatzAdresseField(),

                  const SizedBox(height: 16),
                  _buildEntfernungArbeitsplatzField(),

                  if (!_adressenManuellBearbeitet &&
                      _hasMainAddressChanged) ...[
                    const SizedBox(height: 12),
                    _buildAdresseGueltigAbBanner(theme),
                  ],

                  const SizedBox(height: 20),
                  _buildAdressZeitraemeSection(theme),

                  const SizedBox(height: 24),
                  _buildRollenSection(theme),

                  const SizedBox(height: 24),
                  _buildKfzSection(theme),

                  const SizedBox(height: 32),

                  FilledButton.icon(
                    icon: personProvider.isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check),
                    label: Text(
                      personProvider.isLoading
                          ? 'Wird gespeichert...'
                          : (isEditing
                              ? 'Änderungen speichern'
                              : 'Datensatz anlegen'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    onPressed: personProvider.isLoading
                        ? null
                        : () => _save(currentUser),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVornameField() {
    return TextFormField(
      controller: _vornameController,
      decoration: const InputDecoration(
        labelText: 'Vorname *',
        prefixIcon: Icon(Icons.badge_outlined),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Vorname ist erforderlich';
        return null;
      },
    );
  }

  Widget _buildNameField() {
    return TextFormField(
      controller: _nameController,
      decoration: const InputDecoration(
        labelText: 'Nachname *',
        prefixIcon: Icon(Icons.person_outline),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Nachname ist erforderlich';
        return null;
      },
    );
  }

  Widget _buildEmailField() {
    return TextFormField(
      controller: _emailController,
      decoration: const InputDecoration(
        labelText: 'E-Mail *',
        prefixIcon: Icon(Icons.email_outlined),
        hintText: 'kontakt@beispiel.de',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      keyboardType: TextInputType.emailAddress,
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'E-Mail ist erforderlich';
        if (!v.contains('@') || !v.contains('.'))
          return 'Ungültige E-Mail-Adresse';
        return null;
      },
    );
  }

  Widget _buildTelefonField() {
    return TextFormField(
      controller: _telefonController,
      decoration: const InputDecoration(
        labelText: 'Telefonnummer',
        prefixIcon: Icon(Icons.phone_outlined),
        hintText: '+49 170 1234567',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      keyboardType: TextInputType.phone,
    );
  }

  Widget _buildAdresseField() {
    return TextFormField(
      controller: _adresseController,
      decoration: const InputDecoration(
        labelText: 'Adresse (Wohnort)',
        prefixIcon: Icon(Icons.home_outlined),
        hintText: 'Musterstraße 1, 12345 Musterstadt',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      maxLines: 2,
    );
  }

  Widget _buildArbeitsplatzAdresseField() {
    return TextFormField(
      controller: _arbeitsplatzAdresseController,
      decoration: const InputDecoration(
        labelText: 'Adresse des Arbeitsplatzes',
        prefixIcon: Icon(Icons.work_outline),
        hintText: 'Gewerbepark 4, 12345 Musterstadt',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      maxLines: 2,
    );
  }

  Widget _buildEntfernungArbeitsplatzField() {
    return TextFormField(
      controller: _entfernungController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      decoration: InputDecoration(
        labelText: 'Entfernung zwischen Wohnort und Arbeitsplatz',
        helperText:
            'Wird bei Änderung der Wohnort- oder Arbeitsplatzadresse automatisch per Google Maps (Auto) ermittelt.',
        prefixIcon: const Icon(Icons.route_outlined),
        suffixText: 'km',
        suffixIcon: _isCalculatingDistance
            ? const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : IconButton(
                icon: const Icon(Icons.directions_car_outlined),
                tooltip: 'Entfernung per Google Maps (Auto) neu ermitteln',
                onPressed: () => _recalculateDistance(force: true),
              ),
        hintText: 'z. B. 15,5',
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      validator: (v) {
        if (v != null && v.trim().isNotEmpty) {
          final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
          if (parsed == null || parsed < 0) {
            return 'Bitte eine gültige Entfernung in km eingeben';
          }
        }
        return null;
      },
    );
  }

  Widget _buildGeschlechtField() {
    final theme = Theme.of(context);
    return DropdownButtonFormField<String>(
      initialValue: _selectedGeschlecht,
      decoration: InputDecoration(
        labelText: 'Geschlecht',
        prefixIcon: const Icon(Icons.people_outline),
        border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
        suffixIcon: _selectedGeschlecht != null
            ? IconButton(
                icon: const Icon(Icons.clear, size: 20),
                tooltip: 'Auswahl aufheben',
                onPressed: () {
                  setState(() {
                    _selectedGeschlecht = null;
                  });
                },
              )
            : null,
      ),
      hint: const Text('Bitte auswählen (männlich / weiblich / divers)'),
      isExpanded: true,
      items: Person.geschlechtOptionen.map((val) {
        IconData iconData;
        if (val == 'männlich') {
          iconData = Icons.male;
        } else if (val == 'weiblich') {
          iconData = Icons.female;
        } else {
          iconData = Icons.transgender;
        }
        return DropdownMenuItem<String>(
          value: val,
          child: Row(
            children: [
              Icon(iconData, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Text(val),
            ],
          ),
        );
      }).toList(),
      onChanged: (val) {
        setState(() {
          _selectedGeschlecht = val;
        });
      },
    );
  }

  Future<void> _pickDateInto(TextEditingController controller) async {
    final initial =
        PersonAdresseZeitraum.parseDate(controller.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        controller.text = PersonAdresseZeitraum.formatDate(picked);
      });
    }
  }

  Widget _buildAdresseGueltigAbBanner(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: theme.colorScheme.tertiary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_repeat,
                  size: 18, color: theme.colorScheme.tertiary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Adressänderung zeitlich abgrenzen',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Ab welchem Datum gilt die neue Adresse? Die bisherige Adresse wird automatisch einen Tag zuvor beendet und betroffene Fahrstrecken & Monatsabrechnungen werden neu berechnet. Leer lassen, um die bestehende Adresse direkt zu korrigieren.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _adresseGueltigAbController,
            decoration: InputDecoration(
              labelText: 'Neue Adresse gültig ab (TT.MM.JJJJ)',
              hintText: 'z. B. 01.11.2026 (leer = bisherige korrigieren)',
              prefixIcon: const Icon(Icons.calendar_today_outlined),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_adresseGueltigAbController.text.trim().isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      tooltip: 'Leeren (Korrektur ohne neuen Zeitraum)',
                      onPressed: () {
                        setState(() {
                          _adresseGueltigAbController.clear();
                        });
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.edit_calendar_outlined),
                    tooltip: 'Datum auswählen',
                    onPressed: () => _pickDateInto(_adresseGueltigAbController),
                  ),
                ],
              ),
              filled: true,
              fillColor: theme.colorScheme.surface,
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAdresseZeitraumDialog({int? editIndex}) async {
    final existing = editIndex != null ? _adressen[editIndex] : null;
    final adrCtrl = TextEditingController(
      text: existing?.adresse ?? _adresseController.text.trim(),
    );
    final arbCtrl = TextEditingController(
      text: existing?.arbeitsplatzAdresse ??
          _arbeitsplatzAdresseController.text.trim(),
    );
    final vonCtrl = TextEditingController(
      text: existing != null
          ? existing.datumVonFormatted
          : PersonAdresseZeitraum.formatDate(DateTime.now()),
    );
    final bisCtrl =
        TextEditingController(text: existing?.datumBisFormatted ?? '');
    final distCtrl = TextEditingController(
      text: existing != null && existing.entfernungWohnortArbeitsplatz > 0
          ? existing.entfernungWohnortArbeitsplatz
              .toStringAsFixed(1)
              .replaceAll('.', ',')
          : '',
    );

    final result = await showDialog<PersonAdresseZeitraum>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing != null
              ? 'Adress-Zeitraum bearbeiten'
              : 'Neuer Adress-Zeitraum (Adresswechsel)',
        ),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: adrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Wohnort-Adresse *',
                    prefixIcon: Icon(Icons.home_outlined),
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: arbCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Arbeitsplatz-Adresse',
                    prefixIcon: Icon(Icons.work_outline),
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: vonCtrl,
                        decoration: InputDecoration(
                          labelText: 'Gültig von',
                          hintText: 'TT.MM.JJJJ',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.calendar_today, size: 18),
                            onPressed: () async {
                              final init = PersonAdresseZeitraum.parseDate(
                                      vonCtrl.text) ??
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
                          labelText: 'Gültig bis (leer = offen)',
                          hintText: 'TT.MM.JJJJ',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.calendar_today, size: 18),
                            onPressed: () async {
                              final init = PersonAdresseZeitraum.parseDate(
                                      bisCtrl.text) ??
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
                const SizedBox(height: 12),
                TextField(
                  controller: distCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Entfernung zum Arbeitsplatz (km, optional)',
                    helperText: 'Leer lassen für automatische Berechnung.',
                    border: OutlineInputBorder(),
                  ),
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
              if (adrCtrl.text.trim().isEmpty) return;
              final parsedDist =
                  double.tryParse(distCtrl.text.trim().replaceAll(',', '.')) ??
                      0.0;
              Navigator.of(ctx).pop(
                PersonAdresseZeitraum(
                  id: existing?.id ??
                      'padr_${DateTime.now().millisecondsSinceEpoch}_${_adressen.length + 1}',
                  personId: widget.existingPerson?.id ?? '',
                  adresse: adrCtrl.text.trim(),
                  arbeitsplatzAdresse: arbCtrl.text.trim(),
                  entfernungWohnortArbeitsplatz:
                      parsedDist > 0 ? parsedDist : 0.0,
                  datumVon: PersonAdresseZeitraum.formatDateString(
                      vonCtrl.text.trim()),
                  datumBis: PersonAdresseZeitraum.formatDateString(
                      bisCtrl.text.trim()),
                  updatedAt: DateTime.now().toIso8601String(),
                ),
              );
            },
            child: const Text('Übernehmen'),
          ),
        ],
      ),
    );

    adrCtrl.dispose();
    arbCtrl.dispose();
    vonCtrl.dispose();
    bisCtrl.dispose();
    distCtrl.dispose();

    if (result != null && mounted) {
      setState(() {
        _adressenManuellBearbeitet = true;
        if (editIndex != null) {
          _adressen[editIndex] = result;
        } else {
          // Vorherigen offenen Zeitraum automatisch am Vortag beenden
          final newStart = PersonAdresseZeitraum.parseDate(result.datumVon);
          if (newStart != null) {
            final dayBefore =
                DateTime(newStart.year, newStart.month, newStart.day - 1);
            final dayBeforeStr = PersonAdresseZeitraum.formatDate(dayBefore);
            for (int i = 0; i < _adressen.length; i++) {
              final item = _adressen[i];
              final iVon = PersonAdresseZeitraum.parseDate(item.datumVon);
              final iBis = PersonAdresseZeitraum.parseDate(item.datumBis);
              if ((iVon == null || !iVon.isAfter(dayBefore)) &&
                  (iBis == null || !iBis.isBefore(newStart))) {
                _adressen[i] = item.copyWith(datumBis: dayBeforeStr);
              }
            }
          }
          _adressen.add(result);
        }
        _adressen.sort((a, b) {
          final da = PersonAdresseZeitraum.parseDate(a.datumVon);
          final db = PersonAdresseZeitraum.parseDate(b.datumVon);
          if (da == null && db == null) return 0;
          if (da == null) return -1;
          if (db == null) return 1;
          return da.compareTo(db);
        });

        // Aktuelle Hauptfelder auf den aktuell gültigen/letzten Adress-Zeitraum synchronisieren
        final activeAdr = _adressen.last;
        _adresseController.text = activeAdr.adresse;
        _arbeitsplatzAdresseController.text = activeAdr.arbeitsplatzAdresse;
        if (activeAdr.entfernungWohnortArbeitsplatz > 0) {
          _entfernungController.text = activeAdr.entfernungWohnortArbeitsplatz
              .toStringAsFixed(1)
              .replaceAll('.', ',');
        }
      });
    }
  }

  Widget _buildAdressZeitraemeSection(ThemeData theme) {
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
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_outlined,
                      color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Adress-Zeiträume (${_adressen.length})',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                label: const Text('Adresswechsel / Zeitraum'),
                onPressed: () => _openAdresseZeitraumDialog(),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Hinterlegen Sie Wohnort- oder Arbeitsplatzwechsel mit Gültigkeitszeitraum (Tabellenblatt „PersonAdressen“). Betroffene Fahrstrecken und Monatsabrechnungen werden automatisch angepasst.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (_adressen.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...List.generate(_adressen.length, (idx) {
              final adr = _adressen[idx];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.place_outlined,
                        size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            adr.zeitraumFormatted,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Wohnort: ${adr.adresse.isNotEmpty ? adr.adresse : "Keine Angabe"}',
                            style: theme.textTheme.bodySmall,
                          ),
                          if (adr.arbeitsplatzAdresse.isNotEmpty)
                            Text(
                              'Arbeitsplatz: ${adr.arbeitsplatzAdresse}'
                              '${adr.entfernungWohnortArbeitsplatz > 0 ? " (${adr.entfernungFormatted})" : ""}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      tooltip: 'Zeitraum bearbeiten',
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          _openAdresseZeitraumDialog(editIndex: idx),
                    ),
                    if (_adressen.length > 1)
                      IconButton(
                        icon: Icon(Icons.delete_outline,
                            size: 18, color: theme.colorScheme.error),
                        tooltip: 'Zeitraum entfernen',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() {
                            _adressenManuellBearbeitet = true;
                            _adressen.removeAt(idx);
                          });
                        },
                      ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildRollenSection(ThemeData theme) {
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
          Row(
            children: [
              Icon(Icons.swap_horiz, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'Rollen',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Wählen Sie Ihre Rolle(n) aus. Beide Rollen können gleichzeitig aktiv sein.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            value: _istFahrer,
            onChanged: (val) {
              setState(() {
                _istFahrer = val ?? false;
              });
            },
            title: const Text('Fahrer',
                style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Ich biete Fahrten mit meinem Fahrzeug an'),
            secondary: Icon(
              Icons.directions_car,
              color: _istFahrer
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outline,
            ),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          CheckboxListTile(
            value: _istMitfahrer,
            onChanged: (val) {
              setState(() {
                _istMitfahrer = val ?? false;
              });
            },
            title: const Text('Mitfahrer',
                style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Ich möchte bei anderen mitfahren'),
            secondary: Icon(
              Icons.event_seat,
              color: _istMitfahrer
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outline,
            ),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ],
      ),
    );
  }

  Widget _buildKfzSection(ThemeData theme) {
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
          Row(
            children: [
              Icon(Icons.directions_car_filled_outlined,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'Mein Kfz',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Fahrzeugtyp (Marke, Typ, Zusatz & Baujahr)',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 450) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildKfzMarkeField()),
                        const SizedBox(width: 16),
                        Expanded(child: _buildKfzTypField()),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(flex: 2, child: _buildKfzZusatzField()),
                        const SizedBox(width: 16),
                        Expanded(flex: 1, child: _buildKfzBaujahrField()),
                      ],
                    ),
                  ],
                );
              } else {
                return Column(
                  children: [
                    _buildKfzMarkeField(),
                    const SizedBox(height: 16),
                    _buildKfzTypField(),
                    const SizedBox(height: 16),
                    _buildKfzZusatzField(),
                    const SizedBox(height: 16),
                    _buildKfzBaujahrField(),
                  ],
                );
              }
            },
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 450) {
                return Row(
                  children: [
                    Expanded(child: _buildKennzeichenField()),
                    const SizedBox(width: 16),
                    Expanded(child: _buildAnzahlMitfahrerField(theme)),
                  ],
                );
              } else {
                return Column(
                  children: [
                    _buildKennzeichenField(),
                    const SizedBox(height: 16),
                    _buildAnzahlMitfahrerField(theme),
                  ],
                );
              }
            },
          ),
          const SizedBox(height: 16),
          _buildKostenProKmField(theme),
        ],
      ),
    );
  }

  Widget _buildKfzMarkeField() {
    return TextFormField(
      controller: _kfzMarkeController,
      decoration: const InputDecoration(
        labelText: 'Marke',
        prefixIcon: Icon(Icons.directions_car_outlined),
        hintText: 'z. B. VW, BMW, Audi',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
    );
  }

  Widget _buildKfzTypField() {
    return TextFormField(
      controller: _kfzTypController,
      decoration: const InputDecoration(
        labelText: 'Typ',
        prefixIcon: Icon(Icons.commute_outlined),
        hintText: 'z. B. Passat, Golf, 3er',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
    );
  }

  Widget _buildKfzZusatzField() {
    return TextFormField(
      controller: _kfzZusatzController,
      decoration: const InputDecoration(
        labelText: 'Zusatz',
        prefixIcon: Icon(Icons.info_outline),
        hintText: 'z. B. Variant, Kombi, 2.0 TDI',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
    );
  }

  Widget _buildKfzBaujahrField() {
    return TextFormField(
      controller: _kfzBaujahrController,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      decoration: const InputDecoration(
        labelText: 'Baujahr',
        prefixIcon: Icon(Icons.calendar_today_outlined),
        hintText: 'z. B. 2022',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
    );
  }

  Widget _buildKennzeichenField() {
    return TextFormField(
      controller: _kennzeichenController,
      textCapitalization: TextCapitalization.characters,
      decoration: const InputDecoration(
        labelText: 'Kennzeichen',
        prefixIcon: Icon(Icons.pin_outlined),
        hintText: 'z. B. B-MW 1234',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
    );
  }

  Widget _buildAnzahlMitfahrerField(ThemeData theme) {
    return TextFormField(
      controller: _anzahlMitfahrerController,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: 'Anzahl der Personen, die ich mitnehmen kann',
        prefixIcon: const Icon(Icons.group_add_outlined),
        hintText: '0',
        border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              tooltip: 'Verringern',
              onPressed: () {
                final current =
                    int.tryParse(_anzahlMitfahrerController.text.trim()) ?? 0;
                if (current > 0) {
                  setState(() {
                    _anzahlMitfahrerController.text = (current - 1).toString();
                  });
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'Erhöhen',
              onPressed: () {
                final current =
                    int.tryParse(_anzahlMitfahrerController.text.trim()) ?? 0;
                setState(() {
                  _anzahlMitfahrerController.text = (current + 1).toString();
                });
              },
            ),
          ],
        ),
      ),
      validator: (v) {
        if (v != null && v.trim().isNotEmpty) {
          final parsed = int.tryParse(v.trim());
          if (parsed == null || parsed < 0) {
            return 'Bitte eine gültige Zahl (ab 0) eingeben';
          }
        }
        return null;
      },
    );
  }

  Widget _buildKostenProKmField(ThemeData theme) {
    return TextFormField(
      controller: _kostenProKmController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      decoration: const InputDecoration(
        labelText: 'Kosten pro KM',
        prefixIcon: Icon(Icons.euro_outlined),
        suffixText: '€/km',
        hintText: 'z. B. 0,30',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      validator: (v) {
        if (v != null && v.trim().isNotEmpty) {
          final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
          if (parsed == null || parsed < 0) {
            return 'Bitte einen gültigen Betrag (z. B. 0,30) eingeben';
          }
        }
        return null;
      },
    );
  }
}
