import 'package:flutter/material.dart';
import 'dart:math';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../data/global_data.dart' as gd;
import '../models/challenge.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  // Contrôler l'état actuel du jeu
  int currentStep = 0; // 0: Création des challenges, 1: Jeu en cours
  int currentChallengeIndex = 0;
  bool _isSubmitting = false;

  // Nombre de challenges
  static const int numberOfChallenges = 3;

  // Liste qui stockera les challenges de chaque joueur
  List<Challenge> playerChallenges = [];

  // Listes pour stocker les contrôleurs et les sélections
  late List<TextEditingController> _input1Controllers;
  late List<TextEditingController> _input2Controllers;
  late List<List<TextEditingController>> _forbiddenWordsControllers;
  late List<String> _firstWordSelections;
  late List<String> _thirdWordSelections;
  late List<String> _fourthWordSelections;

  @override
  void initState() {
    super.initState();

    // Initialiser les contrôleurs et les sélections
    _input1Controllers = List.generate(numberOfChallenges, (_) => TextEditingController());
    _input2Controllers = List.generate(numberOfChallenges, (_) => TextEditingController());
    _forbiddenWordsControllers = List.generate(
        numberOfChallenges, (_) => List.generate(3, (_) => TextEditingController()));
    _firstWordSelections = List.generate(numberOfChallenges, (_) => "un");
    _thirdWordSelections = List.generate(numberOfChallenges, (_) => "sur");
    _fourthWordSelections = List.generate(numberOfChallenges, (_) => "un");
  }

  // Générer des suggestions aléatoires
  String getRandomSuggestion(List<String> suggestions) {
    if (suggestions.isEmpty) return "";
    final random = Random();
    return suggestions[random.nextInt(suggestions.length)];
  }

  // Générer des mots interdits pour un mot donné
  List<String> getRandomForbiddenWords(String word) {
    final random = Random();
    List<String> wordSuggestions = gd.forbiddenWordSuggestions[word] ?? [];

    // Si nous avons des suggestions pour ce mot, les utiliser
    if (wordSuggestions.isNotEmpty) {
      // Mélanger la liste pour obtenir des mots aléatoires
      wordSuggestions.shuffle();
      // Retourner les 3 premiers (ou moins si la liste est plus courte)
      return wordSuggestions.take(3).toList();
    } else {
      // Sinon, créer des mots génériques
      return ['Interdit 1', 'Interdit 2', 'Interdit 3'];
    }
  }

  // Valider un challenge
  bool isValidChallenge(int index) {
    if (index < 0 || index >= _input1Controllers.length) return false;

    return _input1Controllers[index].text.isNotEmpty &&
        _input2Controllers[index].text.isNotEmpty &&
        _forbiddenWordsControllers[index].every((controller) => controller.text.isNotEmpty);
  }

  // Valider tous les challenges
  bool areAllChallengesValid() {
    for (int i = 0; i < numberOfChallenges; i++) {
      if (!isValidChallenge(i)) return false;
    }
    return true;
  }

  // Envoyer les challenges à l'API
  Future<void> submitChallenges() async {
    if (!areAllChallengesValid() || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Construire les challenges
      playerChallenges = [];
      for (int i = 0; i < numberOfChallenges; i++) {
        playerChallenges.add(Challenge(
          firstWord: _firstWordSelections[i],
          secondWord: _input1Controllers[i].text,
          thirdWord: _thirdWordSelections[i],
          fourthWord: _fourthWordSelections[i],
          fifthWord: _input2Controllers[i].text,
          forbiddenWords: _forbiddenWordsControllers[i].map((c) => c.text).toList(),
        ));
      }

      // Envoyer les challenges à l'API
      bool success = true;
      for (var challenge in playerChallenges) {
        success = success && await _sendChallengeToApi(challenge);
      }

      if (success && mounted) {
        // Passer à l'écran de chargement
        Navigator.of(context).pushNamed('/loadingScreen', arguments: {
          'challenges': playerChallenges,
        });
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erreur lors de l\'envoi des challenges. Veuillez réessayer.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  // Envoyer un challenge à l'API
  Future<bool> _sendChallengeToApi(Challenge challenge) async {
    try {
      final response = await http.post(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}/challenges'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer ${gd.appToken}',
        },
        body: jsonEncode(challenge.toJson()),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        print('Error sending challenge: ${response.statusCode}');
        print('Response body: ${response.body}');
        return false;
      }
    } catch (e) {
      print('Exception when sending challenge: $e');
      return false;
    }
  }

  @override
  void dispose() {
    // Nettoyer les contrôleurs
    for (var controller in _input1Controllers) {
      controller.dispose();
    }
    for (var controller in _input2Controllers) {
      controller.dispose();
    }
    for (var controllerList in _forbiddenWordsControllers) {
      for (var controller in controllerList) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: Text('Créez vos challenges'),
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
        ),
        body: _buildChallengeCreationScreen(),
        bottomNavigationBar: _buildSubmitButton()
    );
  }

  Widget _buildSubmitButton() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      color: Colors.white,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16.0),
        ),
        onPressed: _isSubmitting ? null : submitChallenges,
        child: _isSubmitting
            ? const CircularProgressIndicator(color: Colors.white)
            : const Text(
          'ENVOYER MES CHALLENGES',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // Écran de création des challenges
  Widget _buildChallengeCreationScreen() {
    List<Widget> children = [];

    // Ajouter la carte d'introduction
    children.add(
        Card(
          margin: const EdgeInsets.only(bottom: 24.0),
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Créez vos challenges !",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Chaque challenge doit être de la forme :\n\"Un/Une [mot 1] Sur/Dans Un/une [mot 2]\"\n\nAjoutez 3 mots interdits pour chaque challenge.",
                  style: TextStyle(fontSize: 15),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.lightbulb_outline, color: Colors.black54),
                  label: const Text("Besoin d'inspiration ?", style: TextStyle(fontSize: 14, color: Colors.black54)),
                  onPressed: () {
                    // Remplir les champs avec des suggestions aléatoires
                    for (int i = 0; i < numberOfChallenges; i++) {
                      setState(() {
                        // Générer des mots pour le challenge
                        String input1 = getRandomSuggestion(gd.input1Suggestions);
                        String input2 = getRandomSuggestion(gd.input2Suggestions);

                        // Remplir les champs principaux
                        _input1Controllers[i].text = input1;
                        _input2Controllers[i].text = input2;

                        // Sélectionner aléatoirement les articles et prépositions
                        _firstWordSelections[i] = Random().nextBool() ? "un" : "une";
                        _thirdWordSelections[i] = Random().nextBool() ? "sur" : "dans";
                        _fourthWordSelections[i] = Random().nextBool() ? "un" : "une";

                        // Générer des mots interdits basés sur les mots du challenge
                        List<String> forbiddenWords1 = getRandomForbiddenWords(input1);
                        List<String> forbiddenWords2 = getRandomForbiddenWords(input2);

                        // Combiner les deux listes et mélanger
                        List<String> allForbiddenWords = [...forbiddenWords1, ...forbiddenWords2];
                        allForbiddenWords.shuffle();

                        // Remplir les champs de mots interdits (en évitant les doublons)
                        Set<String> uniqueWords = {};
                        int wordIndex = 0;

                        for (int j = 0; j < 3 && j < _forbiddenWordsControllers[i].length; j++) {
                          // Trouver un mot unique
                          while (wordIndex < allForbiddenWords.length &&
                              uniqueWords.contains(allForbiddenWords[wordIndex])) {
                            wordIndex++;
                          }

                          // Si on a encore des mots disponibles
                          if (wordIndex < allForbiddenWords.length) {
                            String word = allForbiddenWords[wordIndex];
                            _forbiddenWordsControllers[i][j].text = word;
                            uniqueWords.add(word);
                            wordIndex++;
                          } else {
                            // Sinon utiliser un mot générique
                            _forbiddenWordsControllers[i][j].text = "Interdit ${j+1}";
                          }
                        }
                      });
                    }

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Suggestions complètes ajoutées !'),
                          )
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        )
    );

    // Ajouter les challenges un par un
    for (int i = 0; i < numberOfChallenges; i++) {
      children.add(_buildChallengeInputCard(i));
    }

    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: children,
    );
  }

  // Carte pour créer un challenge
  Widget _buildChallengeInputCard(int index) {
    // Vérification de sécurité
    if (index < 0 || index >= _firstWordSelections.length) {
      return SizedBox(); // Widget vide en cas d'erreur
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 24.0),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Challenge ${index + 1}",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),

            // Structure du challenge - première ligne
            Row(
              children: [
                // Sélecteur Un/Une
                DropdownButton<String>(
                  value: _firstWordSelections[index],
                  items: ["un", "une"].map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value, style: TextStyle(fontSize: 16)),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _firstWordSelections[index] = newValue;
                      });
                    }
                  },
                ),
                const SizedBox(width: 8),
                // Champ pour le premier mot
                Expanded(
                  child: TextField(
                    controller: _input1Controllers[index],
                    decoration: InputDecoration(
                      hintText: "ex: Ninja",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Structure du challenge - deuxième ligne
            Row(
              children: [
                // Sélecteur Sur/Dans
                DropdownButton<String>(
                  value: _thirdWordSelections[index],
                  items: ["sur", "dans"].map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value, style: TextStyle(fontSize: 16)),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _thirdWordSelections[index] = newValue;
                      });
                    }
                  },
                ),
                const SizedBox(width: 8),

                // Sélecteur Un/Une pour le second article
                DropdownButton<String>(
                  value: _fourthWordSelections[index],
                  items: ["un", "une"].map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value, style: TextStyle(fontSize: 16)),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _fourthWordSelections[index] = newValue;
                      });
                    }
                  },
                ),
                const SizedBox(width: 8),

                // Champ pour le second mot
                Expanded(
                  child: TextField(
                    controller: _input2Controllers[index],
                    decoration: InputDecoration(
                      hintText: "ex: Montagne",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                ),
              ],
            ),

            // Aperçu du challenge complet
            Container(
              margin: const EdgeInsets.symmetric(vertical: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                "${_firstWordSelections[index].capitalize()} ${_input1Controllers[index].text} ${_thirdWordSelections[index]} ${_fourthWordSelections[index]} ${_input2Controllers[index].text}",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),

            const Divider(height: 16),

            // Mots interdits
            const Text(
              "Mots interdits",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),

            // 3 champs pour les mots interdits
            for (int j = 0; j < 3 && j < _forbiddenWordsControllers[index].length; j++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: TextField(
                  controller: _forbiddenWordsControllers[index][j],
                  decoration: InputDecoration(
                    hintText: "Mot interdit ${j + 1}",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    prefixIcon: const Icon(Icons.block),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Extension pour capitaliser la première lettre
extension StringExtension on String {
  String capitalize() {
    if (this.isEmpty) return this;
    return "${this[0].toUpperCase()}${this.substring(1)}";
  }
}
