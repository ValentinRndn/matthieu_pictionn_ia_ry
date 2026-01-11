import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Gestionnaire de session et donnees globales de l'application
class SessionManager {
  // Configuration API
  static const String apiBaseUrl = 'https://pictioniary.wevox.cloud/api';

  // Authentification
  static String token = '';
  static int playerId = 0;
  static String playerName = '';

  // Session de jeu
  static int gameId = 0;
  static List<int> teamCyan = [];
  static List<int> teamMagenta = [];
  static int scoreCyan = 0;
  static int scoreMagenta = 0;
  static int currentRound = 0;
  static int nbRounds = 1;

  // Alias pour compatibilite
  static List<int> get team1 => teamCyan;
  static List<int> get team2 => teamMagenta;
  static int get scoreTeam1 => scoreCyan;
  static int get scoreTeam2 => scoreMagenta;

  // Couleurs des equipes (valeurs hex)
  static const int teamCyanColor = 0xFF00D9FF;
  static const int teamMagentaColor = 0xFFFF00FF;

  // Suggestions pour les challenges
  static const List<String> characterSuggestions = [
    'chat', 'chien', 'lion', 'elephant', 'tigre', 'ours',
    'lapin', 'souris', 'cheval', 'vache', 'cochon', 'mouton',
    'robot', 'alien', 'fantome', 'dragon', 'licorne', 'sirene',
    'pirate', 'ninja', 'astronaute', 'chevalier', 'princesse', 'roi',
  ];

  static const List<String> locationSuggestions = [
    'plage', 'montagne', 'foret', 'desert', 'ocean', 'jungle',
    'ville', 'village', 'chateau', 'grotte', 'ile', 'volcan',
    'espace', 'lune', 'mars', 'etoile', 'galaxie', 'nuage',
    'cuisine', 'salon', 'jardin', 'parc', 'ecole', 'hopital',
  ];

  // Alias pour compatibilite avec challenge_builder_view
  static List<String> get input1Suggestions => characterSuggestions;
  static List<String> get input2Suggestions => locationSuggestions;

  static const Map<String, List<String>> forbiddenWordSuggestions = {
    'chat': ['miaou', 'felin', 'griffe', 'moustache', 'ronron'],
    'chien': ['aboyer', 'canin', 'queue', 'os', 'wouf'],
    'lion': ['roi', 'savane', 'criniere', 'rugir', 'felin'],
    'plage': ['sable', 'mer', 'soleil', 'vague', 'parasol'],
    'montagne': ['sommet', 'neige', 'ski', 'altitude', 'pic'],
    'robot': ['machine', 'metal', 'electronique', 'android', 'mecanique'],
  };

  /// Reinitialiser pour une nouvelle partie
  static void initNewGame(int newGameId, String pseudo) {
    gameId = newGameId;
    playerName = pseudo;
    teamCyan = [];
    teamMagenta = [];
    scoreCyan = 0;
    scoreMagenta = 0;
    currentRound = 0;
  }

  /// Rejoindre une partie existante
  static Future<bool> joinGame(int sessionId, {String color = 'cyan'}) async {
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/game_sessions/$sessionId/join'),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'color': color}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['player_id'] != null) {
          playerId = data['player_id'];
        }
        gameId = sessionId;
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('[SessionManager] Error joining game: $e');
      return false;
    }
  }

  /// Changer d'equipe
  static void switchTeam(int id) {
    if (teamCyan.contains(id)) {
      teamCyan.remove(id);
      teamMagenta.add(id);
    } else if (teamMagenta.contains(id)) {
      teamMagenta.remove(id);
      teamCyan.add(id);
    }
  }

  /// Verifier si la partie peut commencer
  static bool canStartGame() {
    return teamCyan.length >= 2 && teamMagenta.length >= 2;
  }

  /// Sauvegarder le token
  static Future<void> saveToken(String newToken) async {
    token = newToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('appToken', newToken);
  }

  /// Supprimer le token (deconnexion)
  static Future<void> clearToken() async {
    token = '';
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('appToken');
  }

  /// Headers d'authentification pour les requetes API
  static Map<String, String> get authHeaders => {
    'Content-Type': 'application/json; charset=UTF-8',
    'Authorization': 'Bearer $token',
  };
}
