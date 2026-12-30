import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/pr_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/home_screen.dart';
import 'services/storage_service.dart';
import 'utils/constants.dart';
import 'utils/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPrefsStorageService.create();
  runApp(PrBookApp(storageService: storage));
}

/// Root widget for the PR Book application.
class PrBookApp extends StatelessWidget {
  const PrBookApp({
    super.key,
    required this.storageService,
  });

  final StorageService storageService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(storageService)..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => PrProvider(storageService)..load(),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settings.themeMode,
            home: const _AppBootstrapGate(),
          );
        },
      ),
    );
  }
}

class _AppBootstrapGate extends StatelessWidget {
  const _AppBootstrapGate();

  @override
  Widget build(BuildContext context) {
    final settingsLoaded = context.select<SettingsProvider, bool>(
      (p) => p.isLoaded,
    );
    final prsLoaded = context.select<PrProvider, bool>(
      (p) => p.isLoaded,
    );

    if (!settingsLoaded || !prsLoaded) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return const HomeScreen();
  }
}
