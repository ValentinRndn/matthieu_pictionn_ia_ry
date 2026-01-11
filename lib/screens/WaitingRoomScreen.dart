import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'dart:developer';
import 'package:http/http.dart' as http;
import '../data/global_data.dart' as gd;
import '../models/player_info.dart';

class WaitingRoomScreen extends StatefulWidget {
  const WaitingRoomScreen({super.key});

  @override
  State<WaitingRoomScreen> createState() => _WaitingRoomScreenState();
}

class _WaitingRoomScreenState extends State<WaitingRoomScreen> {
  Timer? _autoStartTimer;
  Timer? _simulationTimer;
  Timer? _apiRefreshTimer;
  bool _isStartingGame = false;
  bool _isSimulating = false;
  bool _isLoadingPlayers = false;
  String _errorMessage = '';
  final Random _random = Random();

  @override
  void initState() {
    super.initState();

    // Ajouter le joueur à la liste des joueurs de son équipe
    _addCurrentPlayerToTeam();

    // Récupérer les joueurs depuis l'API immédiatement
    fetchPlayersFromApi();

    // Configurer un timer pour rafraîchir les données des joueurs depuis l'API
    debugPrint('===== TIMER: INITIALIZING API REFRESH TIMER =====');
    _apiRefreshTimer = Timer.periodic(Duration(seconds: 20), (timer) {
      debugPrint('===== TIMER: API REFRESH TRIGGERED =====');
      fetchPlayersFromApi();
    });

    // Vérifier périodiquement si les équipes sont complètes
    _autoStartTimer = Timer.periodic(Duration(seconds: 20), (timer) {
      checkAndStartGameIfReady();
    });
  }

  @override
  void dispose() {
    _autoStartTimer?.cancel();
    _simulationTimer?.cancel();
    _apiRefreshTimer?.cancel();
    super.dispose();
  }

  // Log pour le débogage
  void _logDebug(String title, dynamic content) {
    debugPrint('===== DEBUG: $title =====');
    debugPrint(content.toString());
    debugPrint('========================');
  }

  // Récupérer les joueurs de la partie depuis l'API
// Récupérer les joueurs de la partie depuis l'API
  Future<void> fetchPlayersFromApi() async {
    debugPrint('===== FETCH: STARTING API FETCH =====');

    if (!mounted) {
      debugPrint('===== FETCH: ABORTED - WIDGET NOT MOUNTED =====');
      return;
    }

    setState(() {
      _isLoadingPlayers = true;
    });

    try {
      final String endpoint = '${gd.apiBaseUrl}/game_sessions/${gd.gameId}';

      _logDebug('FETCH GAME SESSION', 'URL: $endpoint');

      final response = await http.get(
        Uri.parse(endpoint),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );

      _logDebug('API RESPONSE STATUS', '${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _logDebug('API RESPONSE DATA', data);

        // Vérifier si l'utilisateur actuel est le créateur de la partie
        if (data['player_id'] != null) {
          // Convertir les deux valeurs en chaînes pour une comparaison cohérente
          String apiCreatorId = data['player_id'].toString();
          String currentPlayerId = gd.playerId.toString();

          // Déboguer les valeurs exactes
          debugPrint('===== DETAILED CREATOR CHECK =====');
          debugPrint('API player_id (créateur): "$apiCreatorId" (${apiCreatorId.length} caractères)');
          debugPrint('Local playerId: "$currentPlayerId" (${currentPlayerId.length} caractères)');

          // Afficher les codes de caractères pour détecter des différences invisibles
          debugPrint('API ID codes: ${apiCreatorId.codeUnits}');
          debugPrint('Local ID codes: ${currentPlayerId.codeUnits}');

          // Mettre à jour isGameCreator
          gd.isGameCreator = apiCreatorId == currentPlayerId;

          debugPrint('isGameCreator set to: ${gd.isGameCreator}');
        }

        // Réinitialiser les listes d'IDs des équipes
        gd.team1.clear();
        gd.team2.clear();

        // Créer des listes vides pour les joueurs
        List<PlayerInfo> bluePlayers = [];
        List<PlayerInfo> redPlayers = [];

        // Ensemble des IDs des joueurs à récupérer
        Set<int> playerIdsToFetch = {};

        // Collecter tous les IDs des joueurs de l'équipe bleue
        if (data['blue_team'] != null && data['blue_team'] is List) {
          for (var playerId in data['blue_team']) {
            if (playerId != null) {
              int id = int.parse(playerId.toString());
              playerIdsToFetch.add(id);
              gd.team1.add(id);  // Ajouter l'ID à l'équipe 1 (bleue)
            }
          }
        }

        // Ajouter les joueurs bleus spécifiques si disponibles
        if (data['blue_player_1'] != null) {
          int id = int.parse(data['blue_player_1'].toString());
          playerIdsToFetch.add(id);
          if (!gd.team1.contains(id)) gd.team1.add(id);
        }
        if (data['blue_player_2'] != null) {
          int id = int.parse(data['blue_player_2'].toString());
          playerIdsToFetch.add(id);
          if (!gd.team1.contains(id)) gd.team1.add(id);
        }

        // Collecter tous les IDs des joueurs de l'équipe rouge
        if (data['red_team'] != null && data['red_team'] is List) {
          for (var playerId in data['red_team']) {
            if (playerId != null) {
              int id = int.parse(playerId.toString());
              playerIdsToFetch.add(id);
              gd.team2.add(id);  // Ajouter l'ID à l'équipe 2 (rouge)
            }
          }
        }

        // Ajouter les joueurs rouges spécifiques si disponibles
        if (data['red_player_1'] != null) {
          int id = int.parse(data['red_player_1'].toString());
          playerIdsToFetch.add(id);
          if (!gd.team2.contains(id)) gd.team2.add(id);
        }
        if (data['red_player_2'] != null) {
          int id = int.parse(data['red_player_2'].toString());
          playerIdsToFetch.add(id);
          if (!gd.team2.contains(id)) gd.team2.add(id);
        }

        _logDebug('TEAM 1 IDS', gd.team1);
        _logDebug('TEAM 2 IDS', gd.team2);

        // Ajouter notre propre ID à l'équipe appropriée si nécessaire
        if (gd.playerColor == 'blue' && !gd.team1.contains(gd.playerId)) {
          gd.team1.add(gd.playerId);
        } else if (gd.playerColor == 'red' && !gd.team2.contains(gd.playerId)) {
          gd.team2.add(gd.playerId);
        }

        // Récupérer les informations des joueurs (noms, etc.)
        Map<int, String> playerNames = {};

        // D'abord, ajouter notre propre nom
        if (gd.playerId != null) {
          playerNames[gd.playerId] = gd.pseudo;
        }

        // Récupérer les noms des autres joueurs
        await Future.wait(
            playerIdsToFetch.map((id) async {
              try {
                String name = await PlayerInfoManager.getPlayerName(id);
                playerNames[id] = name;
              } catch (e) {
                _logDebug('ERROR FETCHING PLAYER NAME', 'ID: $id, Error: $e');
                playerNames[id] = 'Joueur $id'; // Nom par défaut en cas d'erreur
              }
            })
        );

        // Traiter les joueurs de l'équipe bleue
        for (var playerId in gd.team1) {
          // Obtenir le nom du joueur
          String playerName = playerNames[playerId] ?? 'Joueur $playerId';

          // Créer un objet PlayerInfo
          final player = PlayerInfo(
            name: playerName,
            teamNumber: 1, // Équipe bleue = 1
            isLeader: playerId.toString() == data['player_id'].toString(), // Le créateur est le leader
            isReady: true,
            isWaiting: false,
          );

          bluePlayers.add(player);
        }

        // Traiter les joueurs de l'équipe rouge
        for (var playerId in gd.team2) {
          // Obtenir le nom du joueur
          String playerName = playerNames[playerId] ?? 'Joueur $playerId';

          // Créer un objet PlayerInfo
          final player = PlayerInfo(
            name: playerName,
            teamNumber: 2, // Équipe rouge = 2
            isLeader: playerId.toString() == data['player_id'].toString(), // Le créateur est le leader
            isReady: true,
            isWaiting: false,
          );

          redPlayers.add(player);
        }

        // Mettre à jour l'interface avec les nouveaux joueurs
        if (mounted) {
          setState(() {
            // Vider les équipes existantes
            TeamManager.clearTeams();

            // Ajouter les joueurs aux équipes
            for (var player in bluePlayers) {
              TeamManager.addPlayer(player);
            }

            for (var player in redPlayers) {
              TeamManager.addPlayer(player);
            }

            // Si notre joueur n'est pas dans les listes, l'ajouter
            bool currentPlayerFound = false;
            final allPlayers = [...bluePlayers, ...redPlayers];

            for (var player in allPlayers) {
              if (player.name == gd.pseudo) {
                currentPlayerFound = true;
                break;
              }
            }

            if (!currentPlayerFound) {
              _addCurrentPlayerToTeam();
            } else {
              // Mettre à jour notre couleur en fonction de l'équipe
              if (gd.team2.contains(gd.playerId)) {
                gd.playerColor = 'red';
              } else if (gd.team1.contains(gd.playerId)) {
                gd.playerColor = 'blue';
              }
            }

            _errorMessage = '';
            _isLoadingPlayers = false;
          });
        }
      } else {
        _logDebug('API ERROR', 'Status code: ${response.statusCode}, Body: ${response.body}');
        setState(() {
          _errorMessage = 'Erreur lors du chargement des joueurs';
          _isLoadingPlayers = false;
        });
      }
    } catch (e) {
      _logDebug('API EXCEPTION', e.toString());
      setState(() {
        _errorMessage = 'Erreur de connexion';
        _isLoadingPlayers = false;
      });
    }
  }

  // Ajouter le joueur actuel à son équipe
  void _addCurrentPlayerToTeam() {
    // Déterminer le numéro d'équipe en fonction de la couleur
    int teamNumber = gd.playerColor == 'blue' ? 1 : 2;

    // Créer un objet PlayerInfo pour le joueur actuel
    PlayerInfo currentPlayer = PlayerInfo(
      name: gd.pseudo,
      teamNumber: teamNumber,
      isLeader: gd.isGameCreator, // Le créateur est le leader
      isReady: true,
      isWaiting: false,
    );

    // Retirer le joueur de toutes les équipes (pour éviter les doublons)
    TeamManager.removePlayerByName(gd.pseudo);

    // Ajouter le joueur à son équipe
    TeamManager.addPlayer(currentPlayer);

    // Si nous sommes le créateur, mettre à jour le statut du joueur sur le serveur
    if (gd.isGameCreator) {
     // updatePlayerStatus();
    }
  }



  // Fonction pour démarrer la simulation de joueurs
  void startSimulation() {
    if (_isSimulating) return;

    setState(() {
      _isSimulating = true;
    });

    _simulationTimer = Timer.periodic(Duration(seconds: 3), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      // Ajouter un joueur simulé
      addSimulatedPlayer();

      // Arrêter la simulation quand les deux équipes sont pleines
      if (TeamManager.allPlayersPresent()) {
        timer.cancel();
        _isSimulating = false;
      }
    });

    // Afficher une notification
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Simulation de joueurs activée')),
    );
  }

  // Ajouter un joueur simulé à une équipe aléatoire
  void addSimulatedPlayer() {
    if (!mounted) return;

    setState(() {
      // Déterminer le nombre de joueurs réels dans chaque équipe
      int team1Count = TeamManager.getTeamPlayers(1)
          .where((player) => !player.isWaiting)
          .length;

      int team2Count = TeamManager.getTeamPlayers(2)
          .where((player) => !player.isWaiting)
          .length;

      // Choisir l'équipe qui a besoin de joueurs
      int teamNumber;
      if (team1Count < 2 && team2Count < 2) {
        // Si les deux équipes ont besoin de joueurs, choisir aléatoirement
        teamNumber = _random.nextBool() ? 1 : 2;
      } else if (team1Count < 2) {
        teamNumber = 1;
      } else if (team2Count < 2) {
        teamNumber = 2;
      } else {
        // Les deux équipes sont pleines
        return;
      }

      // Générer un nom aléatoire pour le joueur simulé
      final names = ['Alex', 'Sam', 'Jamie', 'Casey', 'Taylor', 'Jordan', 'Riley', 'Quinn', 'Avery', 'Morgan'];
      final name = names[_random.nextInt(names.length)] + _random.nextInt(100).toString();

      // Créer et ajouter le joueur simulé
      final simulatedPlayer = PlayerInfo(
        name: name,
        teamNumber: teamNumber,
        isLeader: false,
        isReady: true,
        isWaiting: false,
      );

      // Ajouter le joueur à l'équipe appropriée
      TeamManager.addPlayer(simulatedPlayer);
    });
  }

  // Vérifier si les équipes sont complètes et prêtes à jouer
  void checkAndStartGameIfReady() {
    if (!mounted) return;

    // Vérifier si toutes les conditions sont remplies pour démarrer automatiquement
    bool teamsAreReady = TeamManager.areTeamsReady();
    bool allPlayersPresent = TeamManager.allPlayersPresent();

    // Debug pour voir pourquoi le jeu ne démarre pas
    debugPrint('===== GAME START CHECK =====');
    debugPrint('teamsAreReady: $teamsAreReady');
    debugPrint('allPlayersPresent: $allPlayersPresent');
    debugPrint('isStartingGame: $_isStartingGame');
    debugPrint('isGameCreator: ${gd.isGameCreator}');

    if (teamsAreReady && allPlayersPresent && !_isStartingGame) {
      setState(() {
        _isStartingGame = true;
      });

      // Si nous sommes le créateur, indiquer au serveur que le jeu démarre
      if (gd.isGameCreator) {
        startGameOnServer().then((_) {
          // Afficher un message indiquant que la partie va commencer
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Tous les joueurs sont prêts. Démarrage de la partie...'),
              duration: Duration(seconds: 3),
            ),
          );

          // Démarrer après un court délai pour que tous les joueurs voient le message
          Future.delayed(Duration(seconds: 3), () {
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/game');
            }
          });
        });
      } else {
        // Pour les autres joueurs, vérifier l'état du jeu auprès du serveur
        checkGameStartedOnServer();
      }
    }
  }

// Méthode pour indiquer au serveur que le jeu démarre (pour le créateur)
  Future<void> startGameOnServer() async {
    try {
      final String endpoint = '${gd.apiBaseUrl}/game_sessions/${gd.gameId}/start';

      final response = await http.post(
        Uri.parse(endpoint),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );

      _logDebug('GAME START RESPONSE', 'Status: ${response.statusCode}, Body: ${response.body}');

      return;
    } catch (e) {
      _logDebug('GAME START EXCEPTION', e.toString());
      // Même en cas d'erreur, on continue pour démarrer le jeu localement
      return;
    }
  }

// Pour les joueurs qui ne sont pas créateurs, vérifier si le jeu a démarré
  // Pour les joueurs qui ne sont pas créateurs, vérifier si le jeu a démarré
  Future<void> checkGameStartedOnServer() async {
    try {
      final String endpoint = '${gd.apiBaseUrl}/game_sessions/${gd.gameId}';

      final response = await http.get(
        Uri.parse(endpoint),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // Vérifier si les 4 joueurs sont présents (tous les slots sont non nuls et différents de 0)
        bool allPlayersPresent =
            data['red_player_1'] != null && data['red_player_1'] != 0 &&
                data['red_player_2'] != null && data['red_player_2'] != 0 &&
                data['blue_player_1'] != null && data['blue_player_1'] != 0 &&
                data['blue_player_2'] != null && data['blue_player_2'] != 0;

        // Option alternative: vérifier le statut du jeu si votre API fournit ce champ
        bool gameStarted = data['status'] == 'started' || data['started'] == true;

        if (allPlayersPresent || gameStarted) {
          // Afficher un message indiquant que la partie va commencer
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('La partie va commencer...'),
              duration: Duration(seconds: 2),
            ),
          );

          // Passer à l'écran de jeu après un court délai
          Future.delayed(Duration(seconds: 2), () {
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/game');
            }
          });
        }
      }
    } catch (e) {
      _logDebug('CHECK GAME STARTED EXCEPTION', e.toString());
    }
  }
  // Obtenir le numéro d'équipe à partir de la couleur du joueur
  int getTeamNumberFromColor() {
    // Si la couleur est 'blue', retourner l'équipe 1, sinon (pour 'red') retourner l'équipe 2
    return gd.playerColor == 'blue' ? 1 : 2;
  }

  // Changer la couleur du joueur
  void switchPlayerColor() {
    setState(() {
      // Basculer entre 'blue' et 'red'
      gd.playerColor = gd.playerColor == 'blue' ? 'red' : 'blue';

      // Mettre à jour l'équipe du joueur
      _addCurrentPlayerToTeam();

      // Mettre à jour le statut du joueur sur le serveur
      //updatePlayerStatus();
    });
  }

  Future<void> leaveGame() async {
    try {
      final response = await http.get(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}/leave'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );
      debugPrint('Leave game response status: ${response.statusCode}');
      debugPrint('Leave game response body: ${response.body}');

      if (response.statusCode == 200) {
        debugPrint('Partie quittée avec succès.');
      } else {
        final errorMessage = jsonDecode(response.body)['message'] ?? 'Erreur inconnue';
        debugPrint('Erreur lors de la sortie de la partie : $errorMessage');
      }
    } catch (e) {
      debugPrint('Erreur de connexion : $e');
    }
  }

  Future<bool> _onWillPop() async {
    // Confirmer avant de quitter la partie
    final bool? confirm = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Quitter la partie'),
          content: const Text('Êtes-vous sûr(e) de vouloir quitter la partie ?'),
          actions: [
            TextButton(
              child: const Text('Annuler'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            TextButton(
              child: const Text('Quitter'),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      await leaveGame(); // Appelle la requête pour quitter la partie
      return true; // Permet la navigation vers l'écran précédent
    }

    return false; // Annule la navigation
  }

  @override
  Widget build(BuildContext context) {
    // Obtenir le numéro d'équipe basé sur la couleur du joueur
    int currentTeam = getTeamNumberFromColor();

    // Obtenir les listes de joueurs réels (sans les joueurs en attente)
    List<PlayerInfo> team1RealPlayers = TeamManager.getTeamPlayers(1)
        .where((player) => !player.isWaiting)
        .toList();

    List<PlayerInfo> team2RealPlayers = TeamManager.getTeamPlayers(2)
        .where((player) => !player.isWaiting)
        .toList();

    // Couleurs basées sur gd.playerColor
    final Color blueTeamColor = Color(gd.team1ColorValue);
    final Color redTeamColor = Color(gd.team2ColorValue);

    // Couleurs de texte pour les équipes
    final Color blueTextColor = Colors.blue.shade800;
    final Color redTextColor = Colors.red.shade800;

    // Créer des listes complètes avec des joueurs d'attente pour atteindre toujours 2 joueurs par équipe
    List<PlayerInfo> team1Players = [...team1RealPlayers];
    List<PlayerInfo> team2Players = [...team2RealPlayers];

    // Ajouter des joueurs d'attente pour avoir toujours 2 places par équipe
    while (team1Players.length < 2) {
      team1Players.add(PlayerInfo.waiting(teamNumber: 1));
    }

    while (team2Players.length < 2) {
      team2Players.add(PlayerInfo.waiting(teamNumber: 2));
    }

    // Calculer l'état actuel des équipes
    bool teamsReady = TeamManager.areTeamsReady();
    bool allPlayersPresent = TeamManager.allPlayersPresent();
    var gameId=gd.gameId;
    debugPrint('$gameId');

    // Déterminer le message d'état
    String statusMessage = _isStartingGame
        ? "Démarrage de la partie..."
        : (allPlayersPresent
        ? "Tous les joueurs sont présents !"
        : "En attente de joueurs...");

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: Row(
            children: [
              Text(
                'Salle d\'attente',
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
              SizedBox(width: 8),
              // Indicateur d'équipe dans l'AppBar
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: gd.playerColor == 'blue' ? blueTeamColor : redTeamColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  gd.playerColor == 'blue' ? 'Équipe Bleue' : 'Équipe Rouge',
                  style: TextStyle(
                    color: gd.playerColor == 'blue' ? blueTextColor : redTextColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.white,
          elevation: 1,
          iconTheme: IconThemeData(color: Theme.of(context).colorScheme.primary),
          actions: [
            // Bouton de rafraîchissement manuel
            IconButton(
              icon: Icon(Icons.refresh),
              tooltip: 'Rafraîchir',
              onPressed: _isLoadingPlayers ? null : fetchPlayersFromApi,
            ),
      
          ],
        ),
        body: Container(
          color: Colors.white,
          child: Column(
            children: [
              // En-tête avec code de partie
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    bottom: BorderSide(color: Colors.grey.shade200, width: 1),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'CODE: ${gd.gameId}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.copy, color: Theme.of(context).colorScheme.primary),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Code copié dans le presse-papier')),
                            );
                          },
                        ),
                      ],
                    ),
      
                    // Message d'état des équipes
                    Container(
                      margin: EdgeInsets.only(top: 8),
                      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                      decoration: BoxDecoration(
                        color: _errorMessage.isNotEmpty
                            ? Colors.red.shade50
                            : (_isStartingGame
                            ? Colors.green.shade50
                            : (allPlayersPresent ? Colors.blue.shade50 : Colors.grey.shade100)),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _errorMessage.isNotEmpty
                              ? Colors.red.shade300
                              : (_isStartingGame
                              ? Colors.green.shade300
                              : (allPlayersPresent ? Colors.blue.shade300 : Colors.grey.shade300)),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _errorMessage.isNotEmpty
                                ? Icons.error_outline
                                : (_isStartingGame
                                ? Icons.sports_esports
                                : (allPlayersPresent ? Icons.people : Icons.hourglass_empty)),
                            size: 16,
                            color: _errorMessage.isNotEmpty
                                ? Colors.red.shade700
                                : (_isStartingGame
                                ? Colors.green.shade700
                                : (allPlayersPresent ? Colors.blue.shade700 : Colors.grey.shade700)),
                          ),
                          SizedBox(width: 8),
                          Text(
                            _errorMessage.isNotEmpty ? _errorMessage : statusMessage,
                            style: TextStyle(
                              color: _errorMessage.isNotEmpty
                                  ? Colors.red.shade700
                                  : (_isStartingGame
                                  ? Colors.green.shade700
                                  : (allPlayersPresent ? Colors.blue.shade700 : Colors.grey.shade700)),
                              fontWeight: _isStartingGame || _errorMessage.isNotEmpty ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      
              // Équipes
              Expanded(
                child: _isLoadingPlayers && TeamManager.getAllPlayers().isEmpty
                    ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Chargement des joueurs...'),
                    ],
                  ),
                )
                    : Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      // Équipe Bleue (1)
                      Expanded(
                        child: Stack(
                          children: [
                            _buildTeamCard(
                              context: context,
                              team: 1,
                              color: blueTeamColor,
                              textColor: blueTextColor,
                              players: team1Players,
                            ),
                            // Indicateur d'équipe actuelle
                            if (currentTeam == 1)
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Container(
                                  padding: EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: blueTeamColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: blueTextColor, width: 2),
                                  ),
                                  child: Icon(
                                    Icons.person,
                                    color: blueTextColor,
                                    size: 16,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(width: 16),
                      // Équipe Rouge (2)
                      Expanded(
                        child: Stack(
                          children: [
                            _buildTeamCard(
                              context: context,
                              team: 2,
                              color: redTeamColor,
                              textColor: redTextColor,
                              players: team2Players,
                            ),
                            // Indicateur d'équipe actuelle
                            if (currentTeam == 2)
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Container(
                                  padding: EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: redTeamColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: redTextColor, width: 2),
                                  ),
                                  child: Icon(
                                    Icons.person,
                                    color: redTextColor,
                                    size: 16,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      
              // Boutons d'action
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 3,
                      offset: Offset(0, -1),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: Icon(Icons.swap_horiz),
                        label: Text('Changer d\'équipe'),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(
                            color: gd.playerColor == 'blue' ? Colors.red : Colors.blue,
                          ),
                          foregroundColor: gd.playerColor == 'blue' ? Colors.red : Colors.blue,
                        ),
                        onPressed: _isStartingGame ? null : () {
                          // Changer la couleur/équipe du joueur
                          switchPlayerColor();
      
                          // Afficher un message de confirmation
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Vous avez rejoint l\'équipe ${gd.playerColor == 'blue' ? 'Bleue' : 'Rouge'}'),
                              backgroundColor: gd.playerColor == 'blue' ? Colors.blue : Colors.red,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeamCard({
    required BuildContext context,
    required int team,
    required Color color,
    required Color textColor,
    required List<PlayerInfo> players,
  }) {
    // Déterminer le nom de l'équipe en fonction de la couleur
    String teamName = team == 1 ? 'ÉQUIPE BLEUE' : 'ÉQUIPE ROUGE';

    // Vérifier si c'est l'équipe actuelle du joueur
    bool isCurrentTeam = (team == 1 && gd.playerColor == 'blue') ||
        (team == 2 && gd.playerColor == 'red');

    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isCurrentTeam ? color.withOpacity(1.0) : color.withOpacity(0.5),
          width: isCurrentTeam ? 3 : 1,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(10),
                topRight: Radius.circular(10),
              ),
            ),
            child: Text(
              teamName,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),

          Expanded(
            child: ListView.builder(
              itemCount: players.length,
              padding: EdgeInsets.symmetric(vertical: 8),
              itemBuilder: (context, index) {
                final player = players[index];
                // Vérifier si le nom du joueur est vide et fournir une valeur par défaut
                final String displayName = player.name.isNotEmpty ? player.name : "Joueur";
                final String initials = displayName.isNotEmpty ? displayName[0].toUpperCase() : "?";

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: player.isReady ? color : Colors.grey.shade300,
                    child: player.isWaiting
                        ? Icon(Icons.person_outline, color: textColor)
                        : Text(
                      initials,
                      style: TextStyle(color: textColor),
                    ),
                  ),
                  title: Text(
                    displayName,
                    style: TextStyle(
                      color: Colors.grey.shade800,
                      fontWeight: player.isLeader ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  subtitle: displayName == gd.pseudo ? Text(
                    'Vous',
                    style: TextStyle(
                      color: textColor,
                      fontStyle: FontStyle.italic,
                    ),
                  ) : null,
                  trailing: player.isLeader
                      ? Icon(Icons.star, color: Colors.amber)
                      : (player.isReady && !player.isWaiting
                      ? Icon(Icons.check_circle, color: Colors.green)
                      : null),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}