import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../data/global_data.dart' as gd;

class GuessingScreen extends StatefulWidget {
  const GuessingScreen({super.key});

  @override
  State<GuessingScreen> createState() => _GuessingScreenState();
}

class _GuessingScreenState extends State<GuessingScreen> {
  // Chronomètre
  int _remainingSeconds = 180; // 3 minutes
  Timer? _timer;

  // État du jeu
  bool _isLoading = true;
  bool _isSubmitting = false;
  List<dynamic> _challenges = [];
  int _currentChallengeIndex = 0;
  int _redTeamScore = 0;
  int _blueTeamScore = 0;

  // Contrôleur pour le champ de texte de la réponse
  final TextEditingController _answerController = TextEditingController();

  // Liste des questions amusantes pour encourager la réflexion
  final List<String> _funQuestions = [
    "Qu'est-ce que ce dessin vous inspire ?",
    "Que voyez-vous dans cette image ?",
    "Quel est le concept caché dans ce dessin ?",
    "Pouvez-vous deviner ce que l'artiste a voulu représenter ?",
    "Faites travailler votre imagination... Qu'est-ce que c'est ?",
    "Regardez bien tous les détails. Que représente cette image ?",
    "Si vous deviez décrire cette image en 5 mots, lesquels choisiriez-vous ?",
    "Cherchez l'indice caché dans l'image... Que voyez-vous ?",
    "Un indice : Regardez l'ensemble plutôt que les détails. Qu'est-ce que c'est ?",
    "Cette image raconte une histoire. Quelle est-elle ?",
  ];

  @override
  void initState() {
    super.initState();
    _startTimer();
    _loadChallenges();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _answerController.dispose();
    super.dispose();
  }

  // Démarrer le chronomètre
  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() {
          _remainingSeconds--;
        });
      } else {
        timer.cancel();
        _handleTimeUp();
      }
    });
  }

  // Formatage du temps restant (MM:SS)
  String get formattedTime {
    final minutes = (_remainingSeconds / 60).floor();
    final seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  // Gestion de la fin du temps
  void _handleTimeUp() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Temps écoulé !'),
        content: const Text(
            'Vous n\'avez pas répondu à temps. Voulez-vous passer au challenge suivant ?'
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _moveToNextChallenge();
            },
            child: const Text('Suivant'),
          ),
        ],
      ),
    );
  }

  // Chargement des challenges
  Future<void> _loadChallenges() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.get(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}/myChallengesToGuess'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );

      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');
      var body= jsonDecode(response.body);
      if(response.statusCode==400 && body["message"]=="Game session is not in the guessing phase"){
        if(mounted){
          Navigator.of(context).pushReplacementNamed('/loadingScreenAfterDrawing');
        }
        return;
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint('Decoded data: $data');

        // Vérifiez la structure des données reçues
        if (data != null) {
          debugPrint('Nombre de challenges: ${data.length}');
          if (data.isNotEmpty) {
            debugPrint('Premier challenge: ${data[0]}');
          }
        }

        setState(() {
          _challenges = data ?? [];
          _isLoading = false;
        });

        // Réinitialiser le chronomètre
        _resetTimer();
      } else {
        throw Exception('Échec du chargement des challenges: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Exception: $e');
      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'))
      );
    }
  }

  String _normalize(String s) {
    final lower = s.trim().toLowerCase();
    const from = 'àâäáãåçèéêëìíîïñòóôöõùúûüýÿ';
    const to =   'aaaaaaceeeeiiiinooooouuuuyy';
    String out = '';
    for (int i = 0; i < lower.length; i++) {
      final ch = lower[i];
      final idx = from.indexOf(ch);
      out += idx >= 0 ? to[idx] : ch;
    }
    return out;
  }
  Map<String, dynamic> _validateAnswer(String answer) {
    debugPrint('Vérification de la validité de la réponse: $answer');
    debugPrint('Challenge actuel: ${_challenges[_currentChallengeIndex]}');

    // Récupération du challenge actuel
    final currentChallenge = _challenges[_currentChallengeIndex];

    // Normalisation des mots attendus
    final expectedWords = [
      _normalize(currentChallenge['second_word']),
      _normalize(currentChallenge['fifth_word']),
    ];

    // Décoder les mots interdits si nécessaire
    final forbiddenWords = (currentChallenge['forbidden_words'] is String)
        ? (jsonDecode(currentChallenge['forbidden_words']) as List<dynamic>)
        .map((word) => _normalize(word))
        .toList()
        : (currentChallenge['forbidden_words'] as List<dynamic>)
        .map((word) => _normalize(word))
        .toList();

    debugPrint('Mots attendus: $expectedWords');
    debugPrint('Mots interdits: $forbiddenWords');

    // Normalisation de la réponse
    final normalizedAnswer = _normalize(answer);
    debugPrint('Réponse normalisée: "$normalizedAnswer"');

    // Découper la réponse en mots
    final answerWords = normalizedAnswer.split(RegExp(r'\s+'));
    debugPrint('Mots dans la réponse: $answerWords');

    // Vérification des mots
    final correctWords = <String>[];
    final incorrectWords = <String>[];
    final forbiddenWordsInAnswer = <String>[];

    for (final word in answerWords) {
      if (expectedWords.contains(word)) {
        correctWords.add(word);
      } else if (forbiddenWords.contains(word)) {
        forbiddenWordsInAnswer.add(word);
      } else {
        incorrectWords.add(word);
      }
    }

    // La réponse est valide si elle contient tous les mots attendus et aucun mot interdit
    final isValid = correctWords.length == expectedWords.length &&
        forbiddenWordsInAnswer.isEmpty;

    debugPrint('Mots corrects : $correctWords');
    debugPrint('Mots incorrects : $incorrectWords');
    debugPrint('Mots interdits dans la réponse : $forbiddenWordsInAnswer');
    debugPrint('La réponse est-elle valide ? $isValid');

    return {
      'isValid': isValid,
      'correctWords': correctWords,
      'incorrectWords': incorrectWords,
      'forbiddenWords': forbiddenWordsInAnswer,
    };
  }

  // Envoyer la réponse au challenge actuel
  Future<void> _submitAnswer() async {
    if (_answerController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Veuillez saisir une réponse avant de soumettre'))
      );
      return;
    }

    if (_challenges.isEmpty || _currentChallengeIndex >= _challenges.length) {
      return;
    }
    final validationResult = _validateAnswer(_answerController.text);

    if (!validationResult['isValid']) {

      gd.scoreTeam -=1;
      if(gd.team1.contains(gd.playerId)){
        _blueTeamScore=gd.scoreTeam;
      } else if (gd.team2.contains(gd.playerId)){
        _redTeamScore=gd.scoreTeam;
      }


      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Réponse invalide. '
                'Mots corrects : ${validationResult['correctWords'].join(', ')}. '
          ),
        ),
      );
      return;
    }



    setState(() {
      _isSubmitting = true;
    });

    try {
      final currentChallenge = _challenges[_currentChallengeIndex];

      final response = await http.post(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}/challenges/${currentChallenge['id']}/answer'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${gd.appToken}',
        },
        body: jsonEncode({
          'answer': _answerController.text,
        }),
      );
      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      if (response.statusCode == 200) {
        // Réinitialiser le champ de réponse
        _answerController.clear();

        // Afficher une notification de succès
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Réponse envoyée avec succès !'),
              backgroundColor: Colors.green,
            )
        );

        // Passer au challenge suivant
        _moveToNextChallenge();
      } else {
        throw Exception('Échec de l\'envoi de la réponse: ${response.statusCode}');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'))
      );
    } finally {
      setState(() {
        _isSubmitting = false;
      });
    }
  }

  // Passer au challenge suivant
  void _moveToNextChallenge() {
    if (_currentChallengeIndex < _challenges.length - 1) {
      setState(() {
        _currentChallengeIndex++;
        gd.nbRounds=_currentChallengeIndex;
        _resetTimer();
      });
    } else {
      // Tous les challenges ont été complétés
      _showCompletionDialog();
    }
  }

  // Réinitialiser le chronomètre
  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = 180; // 3 minutes
    });
    _startTimer();
  }

  // Afficher le dialogue de fin
  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Félicitations !'),
        content: const Text(
            'Vous avez répondu à tous les challenges. Retour à l\'écran principal.'
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushReplacementNamed('/loadingScreenAfterDrawing');
            },
            child: const Text('Terminer'),
          ),
        ],
      ),
    );
  }

  // Obtenir une question amusante aléatoire
  String get _randomFunQuestion {
    if (_funQuestions.isEmpty) return "Qu'est-ce que vous voyez ?";
    return _funQuestions[_currentChallengeIndex % _funQuestions.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Devinez le dessin'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          // Chronomètre dans l'appBar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: _remainingSeconds < 60
                  ? Colors.red.withOpacity(0.8)
                  : Colors.black38,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Row(
                children: [
                  const Icon(Icons.timer, size: 20),
                  const SizedBox(width: 4),
                  Text(
                    formattedTime,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _challenges.isEmpty
          ? _buildEmptyState()
          : _buildChallengeView(),
    );
  }

  // Affichage quand il n'y a pas de challenges
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.sentiment_satisfied_alt,
            size: 80,
            color: Colors.grey,
          ),
          const SizedBox(height: 16),
          const Text(
            'Aucun challenge à deviner pour le moment',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Revenez plus tard ou rejoignez une nouvelle partie',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadChallenges,
            child: const Text('Rafraîchir'),
          ),
        ],
      ),
    );
  }

  // Affichage du challenge actuel
  Widget _buildChallengeView() {
    if (_currentChallengeIndex >= _challenges.length) {
      return const Center(child: Text('Tous les challenges sont terminés'));
    }

    final challenge = _challenges[_currentChallengeIndex];

    return SafeArea(
      child: Column(
        children: [
          // Barre de progression des challenges
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.grey[200],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Progression des challenges
                Text(
                  'Challenge ${_currentChallengeIndex + 1}/${_challenges.length}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),

                // Scores des équipes
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$_redTeamScore',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'vs',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$_blueTeamScore',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Contenu principal avec défilement
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Question amusante
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary.withOpacity(0.5),
                      ),
                    ),
                    child: Text(
                      _randomFunQuestion,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Image du challenge
                  Container(
                    height: 300,
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[400]!),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          spreadRadius: 1,
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: // Image du challenge
                    Container(
                      height: 300,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[400]!),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            spreadRadius: 1,
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: challenge['image_path'] != null
                            ? Builder(
                          builder: (context) {
                            // Encoder l'URL pour gérer les caractères spéciaux
                            final String originalUrl = challenge['image_path'].toString();


                            try {
                              // Utiliser cette méthode pour les URLs avec des caractères spéciaux
                              return Image.network(
                                originalUrl,
                                fit: BoxFit.contain,
                                loadingBuilder: (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      value: loadingProgress.expectedTotalBytes != null
                                          ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                          : null,
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) {
                                  debugPrint('Erreur de chargement de l\'image: $error');
                                  debugPrint('Stack trace: $stackTrace');

                                  // Essayer avec une autre approche si la première échoue
                                  return FutureBuilder(
                                    future: http.get(Uri.parse(originalUrl)),
                                    builder: (context, snapshot) {
                                      if (snapshot.connectionState == ConnectionState.waiting) {
                                        return const Center(child: CircularProgressIndicator());
                                      }

                                      if (snapshot.hasError ||
                                          (snapshot.hasData && snapshot.data!.statusCode != 200)) {
                                        return const Center(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.error_outline, size: 48, color: Colors.red),
                                              SizedBox(height: 8),
                                              Text(
                                                "Impossible de charger l'image",
                                                style: TextStyle(color: Colors.red),
                                              ),
                                            ],
                                          ),
                                        );
                                      }

                                      if (snapshot.hasData && snapshot.data!.statusCode == 200) {
                                        // Utiliser les bytes directement
                                        return Image.memory(
                                          snapshot.data!.bodyBytes,
                                          fit: BoxFit.contain,
                                        );
                                      }

                                      return const Center(
                                        child: Text("Erreur inattendue lors du chargement de l'image"),
                                      );
                                    },
                                  );
                                },
                              );
                            } catch (e) {
                              debugPrint('Exception lors de la création de l\'image: $e');
                              return const Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.error_outline, size: 48, color: Colors.red),
                                    SizedBox(height: 8),
                                    Text(
                                      "URL d'image invalide",
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ],
                                ),
                              );
                            }
                          },
                        )
                            : const Center(
                          child: Icon(
                            Icons.image_not_supported,
                            size: 80,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Structure de la réponse (à deviner)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          "Complétez la phrase :",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "${challenge['first_word']} ____ ${challenge['third_word']} ${challenge['fourth_word']} ____",
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Champ de saisie pour la réponse
                  TextField(
                    controller: _answerController,
                    decoration: InputDecoration(
                      labelText: 'Votre réponse',
                      hintText: 'Tapez les deux mots manquants...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.send),
                        onPressed: _isSubmitting ? null : _submitAnswer,
                        tooltip: 'Envoyer la réponse',
                      ),
                    ),
                    onSubmitted: (_) => _submitAnswer(),
                  ),

                  // Message d'aide
                  const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      'Astuce : Essayez de deviner les deux mots manquants dans la phrase',
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Bouton de soumission
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitAnswer,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                        : const Text(
                      'SOUMETTRE MA RÉPONSE',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Bouton pour passer le challenge
                  TextButton.icon(
                    onPressed: _isSubmitting
                        ? null
                        : () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Passer ce challenge ?'),
                          content: const Text(
                              'Voulez-vous vraiment passer ce challenge sans répondre ?'
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Annuler'),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                _moveToNextChallenge();
                              },
                              child: const Text('Passer'),
                            ),
                          ],
                        ),
                      );
                    },
                    icon: const Icon(Icons.skip_next),
                    label: const Text('Passer ce challenge'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}