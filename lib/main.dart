import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'services/session_manager.dart';

// Views - Authentication
import 'views/auth/login_view.dart';
import 'views/auth/profile_loader_view.dart';

// Views - Home
import 'views/home/home_view.dart';

// Views - Game
import 'views/game/lobby_view.dart';
import 'views/game/create_session_view.dart';
import 'views/game/scanner_view.dart';
import 'views/game/challenge_builder_view.dart';
import 'views/game/canvas_view.dart';
import 'views/game/guess_view.dart';
import 'views/game/sync_view.dart';
import 'views/game/sync_after_canvas_view.dart';
import 'views/game/scoreboard_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Orientation portrait uniquement
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Configurer la barre de statut pour le theme sombre
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.darkBackground,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Charger le token persistant
  final prefs = await SharedPreferences.getInstance();
  SessionManager.token = prefs.getString('appToken') ?? '';
  debugPrint('[App] Token loaded: ${SessionManager.token.isNotEmpty}');

  runApp(const PictionaryApp());
}

/// Application principale Pictionary AI
class PictionaryApp extends StatelessWidget {
  const PictionaryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pictionary AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      initialRoute: SessionManager.token.isEmpty ? '/login' : '/profile',
      routes: _buildRoutes(),
    );
  }

  /// Construction des routes de navigation
  Map<String, WidgetBuilder> _buildRoutes() {
    return {
      // Authentication
      '/login': (_) => const LoginView(),
      '/profile': (_) => const ProfileLoaderView(),

      // Home
      '/home': (_) => const HomeView(),

      // Game Flow
      '/create-session': (_) => const CreateSessionView(),
      '/scanner': (_) => const ScannerView(),
      '/lobby': (_) => const LobbyView(),
      '/challenge-builder': (_) => const ChallengeBuilderView(),
      '/sync': (_) => const SyncView(),
      '/canvas': (_) => const CanvasView(),
      '/sync-after-canvas': (_) => const SyncAfterCanvasView(),
      '/guess': (_) => const GuessView(),
      '/scoreboard': (_) => const ScoreboardView(),
    };
  }
}
