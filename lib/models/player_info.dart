// Fichier: models/player_info.dart
import 'dart:convert';
import 'dart:developer';
import 'package:http/http.dart' as http;
import '../data/global_data.dart' as gd;

// Classe pour stocker les informations des joueurs
class PlayerInfo {
  late final String name;
  final bool isReady;
  final bool isLeader;
  final int teamNumber; // 1 ou 2 pour indiquer l'équipe
  final bool isWaiting;

  PlayerInfo({
    required this.name,
    this.isReady = false,
    this.isLeader = false,
    this.teamNumber = 1, // Par défaut, équipe 1
    this.isWaiting = false,
  });

  // Créer une copie modifiée d'un PlayerInfo
  PlayerInfo copyWith({
    String? name,
    bool? isReady,
    bool? isLeader,
    int? teamNumber,
    bool? isWaiting,
  }) {
    return PlayerInfo(
      name: name ?? this.name,
      isReady: isReady ?? this.isReady,
      isLeader: isLeader ?? this.isLeader,
      teamNumber: teamNumber ?? this.teamNumber,
      isWaiting: isWaiting ?? this.isWaiting,
    );
  }

  // Changer l'équipe du joueur
  PlayerInfo switchTeam() {
    return copyWith(
      teamNumber: teamNumber == 1 ? 2 : 1,
    );
  }

  // Marquer le joueur comme prêt/pas prêt
  PlayerInfo setReady(bool ready) {
    return copyWith(
      isReady: ready,
    );
  }

  // Promouvoir le joueur comme leader
  PlayerInfo makeLeader() {
    return copyWith(
      isLeader: true,
    );
  }

  // Révoquer le statut de leader
  PlayerInfo removeLeader() {
    return copyWith(
      isLeader: false,
    );
  }

  // Créer un objet PlayerInfo pour un joueur en attente
  static PlayerInfo waiting({int teamNumber = 1}) {
    return PlayerInfo(
      name: "En attente...",
      isReady: false,
      isLeader: false,
      teamNumber: teamNumber,
      isWaiting: true,
    );
  }

  // Vérifier si deux PlayerInfo sont identiques
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PlayerInfo && other.name == name;
  }

  @override
  int get hashCode => name.hashCode;
}

// Classe pour gérer les informations des joueurs via l'API
class PlayerInfoManager {
  // Cache pour stocker les noms des joueurs déjà récupérés
  static Map<int, String> _playerNameCache = {};

  // Récupérer le nom d'un joueur à partir de son ID
  static Future<String> getPlayerName(int playerId) async {
    // Si le nom est déjà dans le cache, le retourner
    if (_playerNameCache.containsKey(playerId)) {
      return _playerNameCache[playerId]!;
    }

    // Sinon, faire une requête API pour récupérer le nom
    try {
      final String endpoint = '${gd.apiBaseUrl}/players/$playerId';

      final response = await http.get(
        Uri.parse(endpoint),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // Récupérer le nom du joueur depuis la réponse
        String playerName = data['name'] ?? 'Joueur $playerId';

        // Stocker le nom dans le cache
        _playerNameCache[playerId] = playerName;

        return playerName;
      } else {
        log('Erreur lors de la récupération du nom du joueur $playerId: ${response.statusCode}');
        return 'Joueur $playerId';
      }
    } catch (e) {
      log('Exception lors de la récupération du nom du joueur $playerId: $e');
      return 'Joueur $playerId';
    }
  }

  // Effacer le cache des noms
  static void clearNameCache() {
    _playerNameCache.clear();
  }

  // Précharger les noms des joueurs
  static Future<void> preloadPlayerNames(List<int> playerIds) async {
    for (var id in playerIds) {
      await getPlayerName(id);
    }
  }
}

// Gestion des équipes de joueurs
class TeamManager {
  // Liste des joueurs par équipe
  static List<PlayerInfo> team1Players = [];
  static List<PlayerInfo> team2Players = [];

  // Obtenir la liste des joueurs d'une équipe
  static List<PlayerInfo> getTeamPlayers(int teamNumber) {
    return teamNumber == 1 ? team1Players : team2Players;
  }

  // Obtenir tous les joueurs
  static List<PlayerInfo> getAllPlayers() {
    // Retourner tous les joueurs de toutes les équipes
    return [...getTeamPlayers(1), ...getTeamPlayers(2)];
  }

  // Ajouter un joueur à une équipe
  static void addPlayer(PlayerInfo player) {
    int teamNumber = player.teamNumber;
    if (teamNumber == 1) {
      // Vérifier si le joueur existe déjà
      if (!team1Players.contains(player)) {
        team1Players.add(player);
      }
    } else if (teamNumber == 2) {
      if (!team2Players.contains(player)) {
        team2Players.add(player);
      }
    }
  }

  // Changer l'équipe d'un joueur
  static void switchPlayerTeam(String playerName) {
    // Chercher le joueur dans l'équipe 1
    int index1 = team1Players.indexWhere((player) => player.name == playerName && !player.isWaiting);
    if (index1 != -1) {
      // Joueur trouvé dans l'équipe 1, le déplacer vers l'équipe 2
      PlayerInfo player = team1Players.removeAt(index1);
      team2Players.add(player.switchTeam());
      return;
    }

    // Chercher le joueur dans l'équipe 2
    int index2 = team2Players.indexWhere((player) => player.name == playerName && !player.isWaiting);
    if (index2 != -1) {
      // Joueur trouvé dans l'équipe 2, le déplacer vers l'équipe 1
      PlayerInfo player = team2Players.removeAt(index2);
      team1Players.add(player.switchTeam());
    }
  }

  // Mettre à jour l'état d'un joueur
  static void updatePlayer(PlayerInfo updatedPlayer) {
    int teamNumber = updatedPlayer.teamNumber;
    List<PlayerInfo> team = teamNumber == 1 ? team1Players : team2Players;

    int index = team.indexWhere((player) => player.name == updatedPlayer.name);
    if (index != -1) {
      team[index] = updatedPlayer;
    }
  }

  // Marquer un joueur comme prêt
  static void setPlayerReady(String playerName, bool ready) {
    // Chercher dans l'équipe 1
    int index1 = team1Players.indexWhere((player) => player.name == playerName);
    if (index1 != -1) {
      team1Players[index1] = team1Players[index1].setReady(ready);
      return;
    }

    // Chercher dans l'équipe 2
    int index2 = team2Players.indexWhere((player) => player.name == playerName);
    if (index2 != -1) {
      team2Players[index2] = team2Players[index2].setReady(ready);
    }
  }

  // Initialiser les équipes pour une nouvelle partie
  static void initTeams(String creatorName) {
    team1Players = [
      PlayerInfo(name: creatorName, isReady: true, isLeader: true, teamNumber: 1)
    ];
    team2Players = [];
  }

  // Vérifier si toutes les équipes sont prêtes (au moins 1 joueur prêt dans chaque équipe)
  static bool areTeamsReady() {
    bool team1Ready = team1Players.any((player) => player.isReady && !player.isWaiting);
    bool team2Ready = team2Players.any((player) => player.isReady && !player.isWaiting);
    return team1Ready && team2Ready;
  }

  // Obtenir le leader de la partie
  static PlayerInfo? getGameLeader() {
    // Chercher dans l'équipe 1
    for (var player in team1Players) {
      if (player.isLeader) return player;
    }

    // Chercher dans l'équipe 2
    for (var player in team2Players) {
      if (player.isLeader) return player;
    }

    return null;
  }

  // Mettre à jour les joueurs depuis l'API
  static void updatePlayersFromApi(List<PlayerInfo> apiPlayers) {
    // Vider les équipes existantes de tous les joueurs sauf le joueur local
    String localPlayerName = gd.pseudo;

    // Conserver uniquement le joueur local dans chaque équipe
    team1Players.removeWhere((player) => player.name != localPlayerName && !player.isWaiting);
    team2Players.removeWhere((player) => player.name != localPlayerName && !player.isWaiting);

    // Ajouter les joueurs de l'API
    for (var player in apiPlayers) {
      // Ne pas ajouter le joueur local car il est déjà présent
      if (player.name == localPlayerName) continue;

      if (player.teamNumber == 1) {
        team1Players.add(player);
      } else {
        team2Players.add(player);
      }
    }
  }

  // Vérifier si tous les joueurs nécessaires sont présents
  static bool allPlayersPresent() {
    // Vérifier si les deux équipes ont au moins un joueur réel (non en attente)
    bool team1HasPlayer = team1Players.any((player) => !player.isWaiting);
    bool team2HasPlayer = team2Players.any((player) => !player.isWaiting);

    // Vérifier si toutes les places "en attente" sont remplacées par de vrais joueurs
    bool team1Full = team1Players.where((player) => !player.isWaiting).length >= 2;
    bool team2Full = team2Players.where((player) => !player.isWaiting).length >= 2;

    // La partie peut démarrer quand les deux équipes ont au moins un joueur
    // et que chaque équipe a au moins 2 joueurs réels
    return team1HasPlayer && team2HasPlayer && team1Full && team2Full;
  }

  // Supprimer un joueur par son nom
  static void removePlayerByName(String name) {
    // Supprimer le joueur de l'équipe 1
    team1Players.removeWhere((player) => player.name == name);

    // Supprimer le joueur de l'équipe 2
    team2Players.removeWhere((player) => player.name == name);
  }

  // Vider toutes les équipes
  static void clearTeams() {
    team1Players.clear();
    team2Players.clear();
  }
}