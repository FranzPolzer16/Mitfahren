import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/person.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fahrgemeinschaft_provider.dart';
import '../../providers/person_provider.dart';
import '../../providers/settings_provider.dart';
import '../fahrgemeinschaften/fahrgemeinschaft_dialog.dart';
import '../fahrgemeinschaften/fahrgemeinschaften_list_view.dart';
import '../settings/settings_screen.dart';
import 'person_detail_dialog.dart';
import 'person_edit_screen.dart';

class PersonsListScreen extends StatefulWidget {
  const PersonsListScreen({super.key});

  @override
  State<PersonsListScreen> createState() => _PersonsListScreenState();
}

class _PersonsListScreenState extends State<PersonsListScreen> {
  final _searchController = TextEditingController();
  int _selectedTabIndex = 0; // 0 = Personen, 1 = Fahrgemeinschaften

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final auth = context.read<AuthProvider>();
    final currentUser = auth.currentUser;
    if (currentUser != null) {
      final personProvider = context.read<PersonProvider>();
      final fgProvider = context.read<FahrgemeinschaftProvider>();
      await personProvider.fetchPersons(currentUser);
      if (!mounted) return;
      await fgProvider.fetchFahrgemeinschaften(
        currentUser,
        allePersonen: personProvider.persons,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final personProvider = context.watch<PersonProvider>();
    final fgProvider = context.watch<FahrgemeinschaftProvider>();
    final settings = context.watch<SettingsProvider>();
    final currentUser = auth.currentUser;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Nicht authentifiziert.')),
      );
    }

    final myPerson = personProvider.getMyPerson(currentUser);
    final hasMyPerson = myPerson != null;
    final persons = personProvider.getFilteredPersons(currentUser);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _selectedTabIndex == 0
                  ? 'Personenverzeichnis'
                  : 'Fahrgemeinschaften',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              'Angemeldet als: ${currentUser.username} (${currentUser.email})',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: FilledButton.tonalIcon(
              icon: const Icon(Icons.groups_outlined, size: 18),
              label: const Text('Fahrgemeinschaft'),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => const FahrgemeinschaftDialog(),
                );
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Aktualisieren',
            onPressed: (personProvider.isLoading || fgProvider.isLoading)
                ? null
                : _loadData,
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Server & Einstellungen',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Abmelden',
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Abmelden'),
                  content: const Text('Möchten Sie sich wirklich abmelden?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Abbrechen'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Abmelden'),
                    ),
                  ],
                ),
              );
              if (confirm == true && mounted) {
                auth.logout();
              }
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTabIndex,
        onDestinationSelected: (idx) {
          setState(() {
            _selectedTabIndex = idx;
          });
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.people_outline),
            selectedIcon: const Icon(Icons.people),
            label: 'Personen (${personProvider.persons.length})',
          ),
          NavigationDestination(
            icon: const Icon(Icons.groups_outlined),
            selectedIcon: const Icon(Icons.groups),
            label:
                'Fahrgemeinschaften (${fgProvider.fahrgemeinschaften.length})',
          ),
        ],
      ),
      floatingActionButton: _selectedTabIndex == 0
          ? FloatingActionButton.extended(
              icon: Icon(hasMyPerson ? Icons.edit : Icons.person_add),
              label: Text(hasMyPerson ? 'Mein Datensatz' : 'Datensatz anlegen'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PersonEditScreen(existingPerson: myPerson),
                  ),
                );
              },
            )
          : FloatingActionButton.extended(
              icon: const Icon(Icons.group_add),
              label: const Text('Fahrgemeinschaft anlegen'),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => const FahrgemeinschaftDialog(),
                );
              },
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: RefreshIndicator(
            onRefresh: () async => _loadData(),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              children: [
                // Demo-Modus Hinweis
                if (settings.isDemoMode)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            color: Colors.orange.shade800, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Demo-Modus aktiv: Daten werden lokal verwaltet. In den Einstellungen kann die Google Apps Script URL hinterlegt werden.',
                            style: TextStyle(
                                fontSize: 13, color: Colors.orange.shade900),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (_selectedTabIndex == 1) ...[
                  const FahrgemeinschaftenListView(),
                  const SizedBox(height: 80),
                ] else ...[
                  // Statuskarte: Eigener Datensatz
                  _buildMyRecordCard(theme, currentUser, myPerson),

                  const SizedBox(height: 16),

                  // Suchfeld
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText:
                          'Personen durchsuchen (Name, E-Mail, Adresse, Kfz, Kennzeichen, Rolle)...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                personProvider.setSearchQuery('');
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
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                    ),
                    onChanged: (val) {
                      personProvider.setSearchQuery(val);
                      setState(() {});
                    },
                  ),

                  const SizedBox(height: 16),

                  // Zähler & Info
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Alle Personendatensätze (${persons.length})',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Jeder sieht alle • Nur eigener änderbar',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Fehleranzeige
                  if (personProvider.errorMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline,
                              color: theme.colorScheme.error),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              personProvider.errorMessage!,
                              style: TextStyle(
                                  color: theme.colorScheme.onErrorContainer),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Ladeanzeige
                  if (personProvider.isLoading && persons.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (persons.isEmpty)
                    _buildEmptyState(
                        theme, personProvider.searchQuery.isNotEmpty)
                  else
                    ...persons
                        .map((p) => _buildPersonCard(theme, p, currentUser)),

                  const SizedBox(height: 80), // Platz für FAB
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Karte oben für den eigenen Personendatensatz
  Widget _buildMyRecordCard(
      ThemeData theme, dynamic currentUser, Person? myPerson) {
    final hasMyPerson = myPerson != null;

    return Card(
      elevation: 0,
      color: hasMyPerson
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
          : Colors.amber.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasMyPerson
              ? theme.colorScheme.primary.withValues(alpha: 0.3)
              : Colors.amber.shade300,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: hasMyPerson
                  ? theme.colorScheme.primary
                  : Colors.amber.shade700,
              foregroundColor: Colors.white,
              child: Icon(
                hasMyPerson ? Icons.verified_user : Icons.warning_amber_rounded,
                size: 26,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasMyPerson
                        ? 'Ihr Personendatensatz ist aktiv'
                        : 'Noch kein eigener Datensatz vorhanden',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: hasMyPerson
                          ? theme.colorScheme.onSurface
                          : Colors.amber.shade900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasMyPerson
                        ? '${myPerson.fullName} • ${myPerson.email}'
                        : 'Legen Sie Ihren Personendatensatz an, damit andere Mitglieder Sie sehen können.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.tonalIcon(
              icon: Icon(hasMyPerson ? Icons.edit : Icons.add, size: 18),
              label: Text(hasMyPerson ? 'Bearbeiten' : 'Anlegen'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PersonEditScreen(existingPerson: myPerson),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Einzelne Personenkarte in der Liste
  Widget _buildPersonCard(ThemeData theme, Person person, dynamic currentUser) {
    final isOwner =
        person.userEmail.toLowerCase() == currentUser.email.toLowerCase() ||
            person.userId == currentUser.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isOwner
            ? BorderSide(color: theme.colorScheme.primary, width: 1.5)
            : BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          showDialog(
            context: context,
            builder: (_) => PersonDetailDialog(
              person: person,
              currentUser: currentUser,
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kopfzeile: Avatar, Name und Badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: isOwner
                        ? theme.colorScheme.primary
                        : theme.colorScheme.secondaryContainer,
                    foregroundColor: isOwner
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSecondaryContainer,
                    child: Text(
                      person.vorname.isNotEmpty
                          ? person.vorname[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.fullName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (person.email.isNotEmpty)
                          Text(
                            person.email,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isOwner)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        border: Border.all(color: Colors.green.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.person,
                              size: 14, color: Colors.green.shade800),
                          const SizedBox(width: 4),
                          Text(
                            'Mein Datensatz',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade900,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_outline,
                              size: 14,
                              color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text(
                            'Schreibgeschützt',
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Rollen-Badges (Fahrer / Mitfahrer – beide gleichzeitig möglich)
              if (person.istFahrer || person.istMitfahrer) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (person.istFahrer)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.directions_car,
                                size: 14, color: theme.colorScheme.primary),
                            const SizedBox(width: 4),
                            Text(
                              'Fahrer',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (person.istMitfahrer)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.tertiaryContainer
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.event_seat,
                                size: 14, color: theme.colorScheme.tertiary),
                            const SizedBox(width: 4),
                            Text(
                              'Mitfahrer',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],

              // Details
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  if (person.geschlecht.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          person.geschlecht == 'männlich'
                              ? Icons.male
                              : (person.geschlecht == 'weiblich'
                                  ? Icons.female
                                  : Icons.transgender),
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(person.geschlecht,
                            style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  if (person.telefonnummer.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.phone_outlined,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Text(person.telefonnummer,
                            style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  if (person.adresse.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.home_outlined,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            person.adresse,
                            style: theme.textTheme.bodyMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  if (person.arbeitsplatzAdresse.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.work_outline,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            person.arbeitsplatzAdresse,
                            style: theme.textTheme.bodyMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  if (person.entfernungWohnortArbeitsplatz > 0)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.route_outlined,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Text(
                          person.entfernungFormatted,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  if (person.fahrzeugtyp.isNotEmpty ||
                      person.kennzeichen.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.directions_car_outlined,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            [
                              if (person.fahrzeugtyp.isNotEmpty)
                                person.fahrzeugtyp,
                              if (person.kennzeichen.isNotEmpty)
                                '(${person.kennzeichen})',
                            ].join(' '),
                            style: theme.textTheme.bodyMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  if (person.anzahlMitfahrer > 0)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.group_add_outlined,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Text(
                          'Plätze: ${person.anzahlMitfahrer}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  if (person.kostenProKm > 0)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.euro_outlined,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Text(
                          '${person.kostenProKm.toStringAsFixed(2).replaceAll('.', ',')} €/km',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                ],
              ),

              // Aktionsleiste unten
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.info_outline, size: 16),
                    label: const Text('Details'),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => PersonDetailDialog(
                          person: person,
                          currentUser: currentUser,
                        ),
                      );
                    },
                  ),
                  if (isOwner) ...[
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Bearbeiten'),
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                PersonEditScreen(existingPerson: person),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, bool isSearching) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(
            isSearching ? Icons.search_off : Icons.people_outline,
            size: 64,
            color: theme.colorScheme.outline,
          ),
          const SizedBox(height: 16),
          Text(
            isSearching
                ? 'Keine Personendatensätze für diesen Suchbegriff gefunden.'
                : 'Noch keine Personendatensätze vorhanden.',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
