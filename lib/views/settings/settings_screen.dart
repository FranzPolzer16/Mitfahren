import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _urlController;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _urlController = TextEditingController(text: settings.gasUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Server & Einstellungen'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Modus-Karte
              Card(
                elevation: 0,
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            settings.isDemoMode
                                ? Icons.science_outlined
                                : Icons.cloud_done_outlined,
                            color: settings.isDemoMode
                                ? Colors.orange.shade700
                                : Colors.green.shade700,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  settings.isDemoMode
                                      ? 'Demo-Modus aktiv'
                                      : 'Live-Modus aktiv (Google Apps Script)',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  settings.isDemoMode
                                      ? 'Nutzt die lokale Test-Datenbank mit Beispieldaten.'
                                      : 'Sendet Live-Anfragen an das Google Apps Script.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: settings.isDemoMode,
                            onChanged: (val) {
                              settings.setDemoMode(val);
                            },
                          ),
                        ],
                      ),
                      if (settings.isDemoMode) ...[
                        const Divider(height: 24),
                        Text(
                          'Tipp: Im Demo-Modus können Sie die App sofort ausprobieren. Test-Benutzer:\n'
                          '• max@muster.de (Passwort: password123)\n'
                          '• anna@schmidt.de (Passwort: password123)\n'
                          'Oder registrieren Sie einfach ein neues Konto.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // GAS Web App URL Konfiguration
              Text(
                'Google Apps Script Web-App',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Fügen Sie hier die URL Ihrer bereitgestellten Google Apps Script Web-App ein (aus Schritt 4 der Anleitung):',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _urlController,
                decoration: InputDecoration(
                  labelText: 'Web-App URL',
                  hintText: 'https://script.google.com/macros/s/.../exec',
                  prefixIcon: const Icon(Icons.link),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _urlController.clear();
                      settings.setGasUrl('');
                    },
                  ),
                ),
                keyboardType: TextInputType.url,
                onChanged: (val) {
                  settings.setGasUrl(val);
                },
              ),

              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: settings.isTesting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.network_check),
                      label: Text(settings.isTesting
                          ? 'Teste...'
                          : 'Verbindung testen'),
                      onPressed: settings.isTesting
                          ? null
                          : () {
                              settings.testConnection(_urlController.text);
                            },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.save),
                      label: const Text('Speichern'),
                      onPressed: () {
                        settings.setGasUrl(_urlController.text);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Einstellungen wurden gespeichert.'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (settings.testResult != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: settings.isSuccess
                        ? Colors.green.withValues(alpha: 0.12)
                        : Colors.red.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: settings.isSuccess
                          ? Colors.green.shade400
                          : Colors.red.shade400,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        settings.isSuccess ? Icons.check_circle : Icons.error,
                        color: settings.isSuccess
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          settings.testResult!,
                          style: TextStyle(
                            color: settings.isSuccess
                                ? Colors.green.shade900
                                : Colors.red.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 32),

              // Anleitung
              Card(
                elevation: 0,
                color: theme.colorScheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline,
                              color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Kurzanleitung Google Apps Script',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                          '1. Neues Google Spreadsheet auf sheets.new erstellen.'),
                      const SizedBox(height: 4),
                      const Text('2. Erweiterungen -> Apps Script öffnen.'),
                      const SizedBox(height: 4),
                      const Text(
                          '3. Inhalt aus google_apps_script/Code.gs einfügen.'),
                      const SizedBox(height: 4),
                      const Text(
                          '4. Bereitstellen -> Neue Bereitstellung -> Web-App:'),
                      const Padding(
                        padding: EdgeInsets.only(left: 16, top: 4, bottom: 4),
                        child: Text(
                            '• Ausführen als: Ich (Ihre E-Mail)\n• Zugriff: Jeder'),
                      ),
                      const Text(
                          '5. Erhaltene Web-App URL hier einfügen und Demo-Modus ausschalten.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
