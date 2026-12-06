import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/fahrgemeinschaft_provider.dart';
import 'providers/person_provider.dart';
import 'providers/settings_provider.dart';
import 'services/api_service.dart';
import 'services/storage_service.dart';
import 'views/auth/auth_screen.dart';
import 'views/persons/persons_list_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storageService = await StorageService.init();
  final apiService = ApiService(storageService);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(storageService, apiService),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(apiService, storageService),
        ),
        ChangeNotifierProvider(
          create: (_) => PersonProvider(apiService),
        ),
        ChangeNotifierProvider(
          create: (_) => FahrgemeinschaftProvider(apiService),
        ),
      ],
      child: const MitfahrenApp(),
    ),
  );
}

class MitfahrenApp extends StatelessWidget {
  const MitfahrenApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF1976D2); // Angenehmes Blau

    return MaterialApp(
      title: 'Mitfahren - Personenverwaltung',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: const CardThemeData(
          elevation: 1,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: const CardThemeData(
          elevation: 1,
        ),
      ),
      themeMode: ThemeMode.system,
      home: const AppRoot(),
    );
  }
}

class AppRoot extends StatelessWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isAuthenticated) {
      return const PersonsListScreen();
    } else {
      return const AuthScreen();
    }
  }
}
