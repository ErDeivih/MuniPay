import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/team_provider.dart';
import 'screens/firebase_setup_screen.dart';
import 'screens/splash_screen.dart';
import 'services/firebase_config_service.dart';
import 'utils/logger.dart';

/// La app no trae ningún proyecto Firebase «de fábrica»: cada usuario la
/// conecta a SU proyecto. Al arrancar buscamos la conexión guardada en el
/// dispositivo; si existe, se inicializa Firebase con ella. Si no existe
/// (primer arranque) o falla, se muestra la pantalla de conexión, que no
/// necesita Firebase.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? initError;
  UserFirebaseConfig? saved;
  try {
    saved = await FirebaseConfigStorage.load();
  } catch (e) {
    Logger.error('Error leyendo la conexión guardada', error: e, tag: 'INIT');
  }

  if (saved != null) {
    try {
      await Firebase.initializeApp(options: saved.toFirebaseOptions());
      FirebaseConfigService.setReady(true);
      Logger.firebase(
          'Firebase inicializado con el proyecto ${saved.projectId}', 'INIT');
    } catch (e) {
      Logger.error('Error inicializando Firebase con la conexión guardada',
          error: e, tag: 'INIT');
      initError =
          'La conexión guardada (proyecto ${saved.projectId}) no ha funcionado. '
          'Revisa los datos o pega una configuración nueva.\nDetalle: $e';
    }
  }

  runApp(MyApp(initialSetupError: initError));
}

class MyApp extends StatelessWidget {
  final String? initialSetupError;

  const MyApp({super.key, this.initialSetupError});

  ThemeData _theme() => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      );

  @override
  Widget build(BuildContext context) {
    // Al cambiar de conexión, FirebaseConfigService sube la revisión y todo
    // se reconstruye: proveedores nuevos contra el proyecto nuevo.
    return ValueListenableBuilder<int>(
      valueListenable: FirebaseConfigService.revisionNotifier,
      builder: (context, _, __) {
        final ready = FirebaseConfigService.isReady;
        final setup = FirebaseSetupScreen(
          firstRun: true,
          initialError: initialSetupError,
          onConfigured: (config) =>
              FirebaseConfigService.initializeWith(config),
        );
        if (!ready) {
          return MaterialApp(
            title: 'MuniPay',
            debugShowCheckedModeBanner: false,
            theme: _theme(),
            home: setup,
          );
        }
        return MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => TeamProvider()),
          ],
          child: MaterialApp(
            title: 'MuniPay',
            debugShowCheckedModeBanner: false,
            theme: _theme(),
            initialRoute: '/',
            routes: {
              '/': (context) => const SplashScreen(),
            },
          ),
        );
      },
    );
  }
}
