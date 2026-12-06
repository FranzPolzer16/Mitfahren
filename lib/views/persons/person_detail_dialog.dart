import 'package:material_ui/material_ui.dart';
import '../../models/person.dart';
import '../../models/user.dart';
import 'person_edit_screen.dart';

class PersonDetailDialog extends StatelessWidget {
  final Person person;
  final AppUser currentUser;

  const PersonDetailDialog({
    super.key,
    required this.person,
    required this.currentUser,
  });

  bool get isOwner =>
      person.userEmail.toLowerCase() == currentUser.email.toLowerCase() ||
      person.userId == currentUser.id;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header mit Avatar und Name
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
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
                          fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.fullName,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: isOwner
                                ? Colors.green.withValues(alpha: 0.15)
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isOwner
                                    ? Icons.check_circle
                                    : Icons.lock_outline,
                                size: 14,
                                color: isOwner
                                    ? Colors.green.shade700
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isOwner
                                    ? 'Ihr eigener Personendatensatz'
                                    : 'Nur Lesezugriff',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isOwner
                                      ? Colors.green.shade800
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 12),

              if (person.geschlecht.isNotEmpty) ...[
                _buildInfoRow(
                  icon: person.geschlecht == 'männlich'
                      ? Icons.male
                      : (person.geschlecht == 'weiblich'
                          ? Icons.female
                          : Icons.transgender),
                  title: 'Geschlecht',
                  value: person.geschlecht,
                  theme: theme,
                ),
                const SizedBox(height: 12),
              ],

              _buildInfoRow(
                icon: Icons.swap_horiz,
                title: 'Rollen',
                value: person.rollenText,
                theme: theme,
              ),
              const SizedBox(height: 12),

              _buildInfoRow(
                icon: Icons.email_outlined,
                title: 'E-Mail',
                value: person.email.isNotEmpty ? person.email : 'Keine Angabe',
                theme: theme,
              ),
              const SizedBox(height: 12),

              _buildInfoRow(
                icon: Icons.phone_outlined,
                title: 'Telefonnummer',
                value: person.telefonnummer.isNotEmpty
                    ? person.telefonnummer
                    : 'Keine Angabe',
                theme: theme,
              ),
              const SizedBox(height: 12),

              _buildInfoRow(
                icon: Icons.home_outlined,
                title: 'Adresse (Wohnort)',
                value:
                    person.adresse.isNotEmpty ? person.adresse : 'Keine Angabe',
                theme: theme,
              ),
              const SizedBox(height: 12),

              _buildInfoRow(
                icon: Icons.work_outline,
                title: 'Adresse des Arbeitsplatzes',
                value: person.arbeitsplatzAdresse.isNotEmpty
                    ? person.arbeitsplatzAdresse
                    : 'Keine Angabe',
                theme: theme,
              ),
              const SizedBox(height: 12),

              _buildInfoRow(
                icon: Icons.route_outlined,
                title: 'Entfernung zwischen Wohnort und Arbeitsplatz',
                value: person.entfernungWohnortArbeitsplatz > 0
                    ? person.entfernungFormatted
                    : 'Keine Angabe',
                theme: theme,
              ),

              if (person.adressen.length > 1 ||
                  person.adressen.any((a) =>
                      a.datumVonFormatted.isNotEmpty ||
                      a.datumBisFormatted.isNotEmpty)) ...[
                const SizedBox(height: 12),
                Text(
                  'Adress-Zeiträume (${person.adressen.length})',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                ...person.adressen.map((a) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: theme.colorScheme.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.zeitraumFormatted,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          Text(
                            'Wohnort: ${a.adresse}',
                            style: theme.textTheme.bodySmall,
                          ),
                          if (a.arbeitsplatzAdresse.isNotEmpty)
                            Text(
                              'Arbeitsplatz: ${a.arbeitsplatzAdresse}'
                              '${a.entfernungWohnortArbeitsplatz > 0 ? " (${a.entfernungFormatted})" : ""}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    )),
              ],

              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                'Mein Kfz – Fahrzeugtyp',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 10),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildInfoRow(
                      icon: Icons.directions_car_outlined,
                      title: 'Marke',
                      value: person.kfzMarke.isNotEmpty
                          ? person.kfzMarke
                          : 'Keine Angabe',
                      theme: theme,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildInfoRow(
                      icon: Icons.commute_outlined,
                      title: 'Typ',
                      value: person.kfzTyp.isNotEmpty
                          ? person.kfzTyp
                          : 'Keine Angabe',
                      theme: theme,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildInfoRow(
                      icon: Icons.info_outline,
                      title: 'Zusatz',
                      value: person.kfzZusatz.isNotEmpty
                          ? person.kfzZusatz
                          : 'Keine Angabe',
                      theme: theme,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildInfoRow(
                      icon: Icons.calendar_today_outlined,
                      title: 'Baujahr',
                      value: person.kfzBaujahr.isNotEmpty
                          ? person.kfzBaujahr
                          : 'Keine Angabe',
                      theme: theme,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              _buildInfoRow(
                icon: Icons.pin_outlined,
                title: 'Kennzeichen',
                value: person.kennzeichen.isNotEmpty
                    ? person.kennzeichen
                    : 'Keine Angabe',
                theme: theme,
              ),
              const SizedBox(height: 12),

              _buildInfoRow(
                icon: Icons.group_add_outlined,
                title: 'Anzahl der Personen, die ich mitnehmen kann',
                value: '${person.anzahlMitfahrer}',
                theme: theme,
              ),
              const SizedBox(height: 12),

              _buildInfoRow(
                icon: Icons.euro_outlined,
                title: 'Kosten pro KM',
                value: person.kostenProKm > 0
                    ? '${person.kostenProKm.toStringAsFixed(2).replaceAll('.', ',')} €/km'
                    : 'Keine Angabe',
                theme: theme,
              ),

              if (person.updatedAt != null && person.updatedAt!.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildInfoRow(
                  icon: Icons.update,
                  title: 'Zuletzt aktualisiert',
                  value: _formatDate(person.updatedAt!),
                  theme: theme,
                ),
              ],

              const SizedBox(height: 24),

              // Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Schließen'),
                  ),
                  if (isOwner) ...[
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Bearbeiten'),
                      onPressed: () {
                        Navigator.of(context).pop();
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

  Widget _buildInfoRow({
    required IconData icon,
    required String title,
    required String value,
    required ThemeData theme,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDate(String isoString) {
    try {
      final date = DateTime.parse(isoString).toLocal();
      return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} Uhr';
    } catch (_) {
      return isoString;
    }
  }
}
