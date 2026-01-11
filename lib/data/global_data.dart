// Fichier: data/global_data.dart
import '../models/player_info.dart';

// Variables globales
int gameId = -1;
String pseudo = "";
int playerId= -1;
String playerColor = '0xFF2196F3'; // Couleur par défaut (bleu)
Map<int, String> _playerNameCache = {};
Map<int,String> myChallenges={};
int scoreTeam = 0;
List<int> team1 = [];
List<int> team2 = [];
int scoreTeam1 = 0;
int scoreTeam2 = 0;

String appToken = '';
// URL de base de l'API
String apiBaseUrl = 'https://pictioniary.wevox.cloud/api';

// Autres variables globales au besoin
bool isGameCreator = false;

// Couleurs des équipes (peuvent être modifiées)
int team1ColorValue = 0xFF2196F3; // Bleu
int team2ColorValue = 0xFFF44336; // Rouge

// Initialiser les données pour une nouvelle partie
void initNewGame(int newGameId, String playerName) {
  gameId = newGameId;
  pseudo = playerName;
  isGameCreator = true;

  // Réinitialiser les équipes
  TeamManager.initTeams(playerName);
}

// Initialiser les données quand on rejoint une partie
void joinGame(int existingGameId, String playerName, int teamNumber) {
  gameId = existingGameId;
  pseudo = playerName;
  isGameCreator = false;

  // Ajouter le joueur à l'équipe spécifiée
  PlayerInfo newPlayer = PlayerInfo(
      name: playerName,
      isReady: true,
      teamNumber: teamNumber
  );
  TeamManager.addPlayer(newPlayer);
}

// Changer d'équipe
void switchTeam() {
  TeamManager.switchPlayerTeam(pseudo);
}

// Vérifier si toutes les conditions sont réunies pour démarrer la partie
bool canStartGame() {
  return isGameCreator && TeamManager.areTeamsReady();
}


// Liste de suggestions pour faciliter la création
List<String> input1Suggestions = [
  'Astronaute', 'Clown', 'Chef', 'Pompier', 'Sirène',
  'Robot', 'Extraterrestre', 'Zombie', 'Ninja', 'Vampire',
  'Sorcière', 'Pirate', 'Cowboy', 'Superhéros', 'Détective'
];

List<String> input2Suggestions = [
  'Plage', 'Montagne', 'Jungle', 'Désert', 'Océan',
  'Lune', 'Supermarché', 'Bibliothèque', 'Zoo', 'Parc',
  'Vaisseau spatial', 'Château', 'Navire', 'Train', 'Avion'
];


Map<String, List<String>> forbiddenWordSuggestions = {
  'Astronaute': ['Espace', 'Fusée', 'Planète', 'NASA', 'Combinaison'],
  'Clown': ['Cirque', 'Nez rouge', 'Rire', 'Blague', 'Maquillage'],
  'Chef': ['Cuisine', 'Restaurant', 'Recette', 'Nourriture', 'Toque'],
  'Pompier': ['Feu', 'Camion', 'Incendie', 'Eau', 'Caserne'],
  'Sirène': ['Océan', 'Mer', 'Queue', 'Poisson', 'Chant'],
  'Robot': ['Métal', 'Intelligence', 'Programme', 'Machine', 'Automatique'],
  'Extraterrestre': ['Espace', 'OVNI', 'Planète', 'Alien', 'Galaxie'],
  'Zombie': ['Mort', 'Cerveau', 'Apocalypse', 'Manger', 'Lent'],
  'Ninja': ['Japon', 'Épée', 'Silencieux', 'Combat', 'Noir'],
  'Vampire': ['Sang', 'Nuit', 'Chauve-souris', 'Dents', 'Immortel'],
  'Sorcière': ['Magie', 'Potion', 'Balai', 'Sort', 'Chapeau'],
  'Pirate': ['Bateau', 'Trésor', 'Mer', 'Épée', 'Capitaine'],
  'Cowboy': ['Cheval', 'Ouest', 'Chapeau', 'Pistolet', 'Ranch'],
  'Superhéros': ['Pouvoir', 'Cape', 'Masque', 'Sauver', 'Voler'],
  'Détective': ['Enquête', 'Mystère', 'Indice', 'Loupe', 'Crime'],

  'Plage': ['Sable', 'Mer', 'Soleil', 'Vagues', 'Parasol'],
  'Montagne': ['Neige', 'Sommet', 'Escalade', 'Altitude', 'Rocher'],
  'Jungle': ['Arbre', 'Tropical', 'Sauvage', 'Vert', 'Animal'],
  'Désert': ['Sable', 'Chaud', 'Sec', 'Cactus', 'Dune'],
  'Océan': ['Eau', 'Mer', 'Vague', 'Poisson', 'Profond'],
  'Lune': ['Espace', 'Nuit', 'Étoile', 'Cratère', 'Terre'],
  'Supermarché': ['Acheter', 'Nourriture', 'Caddie', 'Caisse', 'Produit'],
  'Bibliothèque': ['Livre', 'Lire', 'Silence', 'Étagère', 'Étudier'],
  'Zoo': ['Animal', 'Cage', 'Sauvage', 'Visiteur', 'Lion'],
  'Parc': ['Jeu', 'Enfant', 'Herbe', 'Arbre', 'Banc'],
  'Vaisseau spatial': ['Espace', 'Planète', 'Fusée', 'Astronaute', 'Étoile'],
  'Château': ['Roi', 'Princesse', 'Tour', 'Médiéval', 'Pierre'],
  'Navire': ['Mer', 'Océan', 'Capitaine', 'Voile', 'Marin'],
  'Train': ['Rail', 'Gare', 'Voyage', 'Wagon', 'Conducteur'],
  'Avion': ['Vol', 'Ciel', 'Aile', 'Pilote', 'Passager'],
};

int nbRounds = 0;