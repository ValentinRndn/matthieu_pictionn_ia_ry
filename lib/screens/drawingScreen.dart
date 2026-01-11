import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../data/global_data.dart' as gd;

class DrawingScreen extends StatefulWidget {
  const DrawingScreen({super.key});

  @override
  State<DrawingScreen> createState() => _DrawingScreenState();
}

class _DrawingScreenState extends State<DrawingScreen> {
  final TextEditingController _promptController = TextEditingController();

  bool _isFirstClick= true;
  int _generateCount=0;
  String? _generatedImageUrl;
  bool _isGenerating = false;
  bool _isSending = false;

  List<Map<String, dynamic>> _challengesWithPrompt = [];
  int _currentChallengeIndex = 0;


  // Chrono
  int _remainingSeconds = 300;
  Timer? _timer;

  // Challenge
  Map<String, dynamic>? _currentChallenge;
  bool _isLoadingChallenge = true;

  // Formatage du temps restant (MM:SS)
  String get formattedTime {
    final minutes = (_remainingSeconds / 60).floor();
    final seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _loadChallenge();
  }


  @override
  void dispose() {
    _timer?.cancel();
    _promptController.dispose();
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
      //  _handleTimeUp();
      }
    });
  }

  // Gestion de la fin du temps
  void _handleTimeUp() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Temps écoulé !'),
        content: const Text('Vous devez envoyer votre dessin.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _sendImage();
            },
            child: const Text('Envoyer'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadChallenge() async {
    setState(() {
      _isLoadingChallenge = true;
    });

    try {
      final response = await http.get(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}/myChallenges'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );
      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');
      var body=jsonDecode(response.body);
      if(response.statusCode == 400 && body['message'] == 'Game session is not in the drawing phase'){
        // Pas de challenge dispo, on passe direct au guessing
        Navigator.of(context).pushReplacementNamed('/guessingScreen');
        return;
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as List<dynamic>;

        // Récupérer uniquement les challenges où prompt est null
        final _challengesWithoutPrompt = data
            .where((challenge) => challenge['prompt'] == null)
            .map((c) => c as Map<String, dynamic>)
            .toList();

        debugPrint('Challenges without prompt: $_challengesWithoutPrompt');

        if (_challengesWithoutPrompt.isNotEmpty) {
          _currentChallengeIndex = 0;
          _currentChallenge = _challengesWithoutPrompt[_currentChallengeIndex]; // <-- utiliser la bonne liste
          _isLoadingChallenge = false;
          _startTimer();
        } else {
          _isLoadingChallenge = false;
         _checkSessionStatus();
        }

    } else {
        throw Exception('Échec de la récupération du challenge: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isLoadingChallenge = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur challenge: $e')),
      );
    }
  }



  // Générer une image basée sur le prompt
  Future<void> _generateImage() async {
    if (_promptController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Veuillez saisir un prompt pour générer une image'))
      );
      return;
    }
    if (_generateCount >= 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vous avez atteint la limite de 2 générations.')),
      );
      return;
    }

    if(_isFirstClick){
      _isFirstClick=false;
    }
    else{
      gd.scoreTeam -= 10;
    }

    setState(() {
      _isGenerating = true;
    });

    try {
      setState(() {
        _isGenerating = true;
      });

      final response = await http.post(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}/challenges/${_currentChallenge!['id']}/draw'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${gd.appToken}',
        },
        body: jsonEncode({
          'prompt': _promptController.text,
          'real': false,

        }),
      );

      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final path = data['image_path'] as String?;

        setState(() {
          _generatedImageUrl = path;
          _isGenerating = false; // afficher l’image maintenant
        });

        debugPrint('Generated Image URL: $_generatedImageUrl');
      }
      else if(response.statusCode == 400) {
        final data = jsonDecode(response.body);
        setState(() {
          _isGenerating = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur génération: ${data['message']}')),
        );
      }
      else {
        throw Exception('Échec de la génération d\'image: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isGenerating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur génération: $e')),
      );
    }
  }

  Future<void> _sendImage() async {
    if (_generatedImageUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucune image à envoyer. Veuillez d\'abord générer une image.')),
      );
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      // Réinitialiser l'image générée pour le nouveau challenge
      _generatedImageUrl = null;

      // Recharge les challenges depuis le serveur et met à jour le challenge courant
      await _loadChallenge();

      setState(() {
        _isSending = false;
        _remainingSeconds = 300; // réinitialiser le chrono
      });

      // Lancer le chrono pour le nouveau challenge si nécessaire
      if (_currentChallenge != null) {
        _startTimer();
      } else {
        // Aucun challenge restant → vérifier le status de la session
        _checkSessionStatus();
      }

    } catch (e) {
      setState(() {
        _isSending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e')),
      );
    }
  }



  Future<void> _checkSessionStatus() async {
    try {
      final response = await http.get(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final status = data['status']; // statut de la session : "waiting", "guessing", etc.
        final timerFinished = data['timer_finished'] ?? false;
        debugPrint('Session status: $status, timerFinished: $timerFinished');

        if(status == 'guessing' || timerFinished){
          Navigator.of(context).pushReplacementNamed('/guessingScreen');
        }
        else{
          Navigator.of(context).pushNamed('/loadingScreenAfterDrawing');
        }

      }
        else {
        throw Exception('Échec de récupération du status: ${response.statusCode}');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e')),
      );
    }
  }





  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Créez votre dessin'),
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
      // Utilisez un LayoutBuilder pour gérer l'espace disponible
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: GestureDetector(
                onTap: () => FocusScope.of(context).unfocus(),
                child: ConstrainedBox(
                  // minHeight = hauteur disponible fournie par LayoutBuilder (finie)
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ───── Bloc Challenge ─────
                        if (_isLoadingChallenge)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                CircularProgressIndicator(),
                              ],
                            ),
                          ),

                        if (!_isLoadingChallenge && _currentChallenge != null) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Votre challenge",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  // concatène proprement les mots (s'il y en a)
                                  "${_currentChallenge!['first_word'] ?? ''} "
                                      "${_currentChallenge!['second_word'] ?? ''} "
                                      "${_currentChallenge!['third_word'] ?? ''} "
                                      "${_currentChallenge!['fourth_word'] ?? ''} "
                                      "${_currentChallenge!['fifth_word'] ?? ''}".trim(),
                                  style: const TextStyle(fontSize: 16),
                                ),
                                const SizedBox(height: 8),
                                if (_currentChallenge!['forbidden_words'] != null)
                                  Text(
                                    "Mots interdits : ${_currentChallenge!['forbidden_words']}",
                                    style: TextStyle(fontSize: 12, color: Colors.red[700]),
                                  ),
                              ],
                            ),
                          ),

                          // optionnel : si tu veux remplir automatiquement le prompt
                          // si le prompt du challenge est null et que le champ est vide
                          // uncommenter si souhaité :
                          // if (_promptController.text.isEmpty) {
                          //   _promptController.text =
                          //     "${_currentChallenge!['first_word'] ?? ''} "
                          //     "${_currentChallenge!['second_word'] ?? ''} "
                          //     "${_currentChallenge!['third_word'] ?? ''} "
                          //     "${_currentChallenge!['fourth_word'] ?? ''} "
                          //     "${_currentChallenge!['fifth_word'] ?? ''}".trim();
                          //   // et lancer le chrono maintenant si besoin :
                          //   // _startTimer();
                          // }

                        ],

                        // ───── Zone d'image ─────
                        Container(
                          height: constraints.maxHeight * 0.5, // 50% de la hauteur visible
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[400]!),
                          ),
                          child: _isGenerating
                              ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 16),
                                Text(
                                  'Génération en cours...',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Cela peut prendre quelques secondes',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          )
                              : _generatedImageUrl != null
                              ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              _generatedImageUrl!,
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
                            ),
                          )
                              : const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.image_outlined,
                                  size: 80,
                                  color: Colors.grey,
                                ),
                                SizedBox(height: 16),
                                Text(
                                  'Saisissez un prompt et générez une image',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ───── Boutons d'action ─────
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _isGenerating || _isSending ? null : _generateImage,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Générer'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Theme.of(context).colorScheme.secondary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _isGenerating || _isSending || _generatedImageUrl == null
                                    ? null
                                    : _sendImage,
                                icon: _isSending
                                    ? Container(
                                  width: 24,
                                  height: 24,
                                  padding: const EdgeInsets.all(2.0),
                                  child: const CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 3,
                                  ),
                                )
                                    : const Icon(Icons.send),
                                label: const Text('Envoyer'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Theme.of(context).colorScheme.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // ───── Zone de texte pour le prompt ─────
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Prompt pour l\'IA',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _promptController,
                                decoration: InputDecoration(
                                  hintText: 'Décrivez l\'image que vous souhaitez générer...',
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(color: Colors.grey[400]!),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                      color: Theme.of(context).colorScheme.primary,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                maxLines: 3,
                                textInputAction: TextInputAction.done,
                                onEditingComplete: () {
                                  FocusScope.of(context).unfocus();
                                },
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Essayez d\'être précis et descriptif pour obtenir le meilleur résultat possible.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // pour que la colonne remplisse l'espace restant si besoin
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),



    );
  }
}