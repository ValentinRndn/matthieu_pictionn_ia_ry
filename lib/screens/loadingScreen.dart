import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../data/global_data.dart' as gd;

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  int _dotCount = 3; // Nombre de points dans "En attente..."
  bool _showTip = true; // Pour alterner l'affichage des conseils
  int _currentTipIndex = 0;
  Timer? _gameCheckTimer; // Timer pour vérifier l'état de la partie
  bool _isCheckingGame = false; // Flag pour éviter les requêtes multiples
  int _challengeCount = 0; // Nombre de challenges actuellement dans la partie
  bool _isManuallyReloading = false; // Indicateur de rechargement manuel

  // Liste de conseils et astuces à afficher pendant le chargement
  final List<String> _tips = [
    "Utilisez des mots spécifiques pour rendre le challenge plus intéressant !",
    "Choisissez des mots interdits qui viennent naturellement à l'esprit pour ce challenge.",
    "N'hésitez pas à être créatif dans vos descriptions !",
    "Pensez à des situations improbables pour plus de fun.",
    "Les mots interdits les plus évidents sont souvent les plus efficaces.",
    "Un bon challenge doit être difficile mais pas impossible.",
    "Les combinaisons inattendues font souvent les meilleurs challenges !",
    "Regardez autour de vous pour trouver l'inspiration.",
    "Pensez aux détails qui rendent votre challenge unique.",
    "Les meilleurs challenges sont ceux qui racontent une histoire.",
  ];

  @override
  void initState() {
    super.initState();

    // Timer pour mettre à jour les points de chargement
    _updateDots();

    // Timer pour alterner les conseils
    _updateTip();

    // Vérifier immédiatement l'état de la partie
    _fetchGameStatus();

    // Configurer le timer pour vérifier l'état de la partie toutes les minutes
    _gameCheckTimer = Timer.periodic(
        const Duration(minutes: 1),
            (_) => _fetchGameStatus()
    );
  }

  @override
  void dispose() {
    _gameCheckTimer?.cancel();
    super.dispose();
  }

  void _updateDots() {
    if (mounted) {
      setState(() {
        _dotCount = (_dotCount % 3) + 1;
      });
      Future.delayed(const Duration(milliseconds: 500), _updateDots);
    }
  }

  void _updateTip() {
    if (mounted) {
      setState(() {
        _showTip = !_showTip;
        if (_showTip) {
          _currentTipIndex = (_currentTipIndex + 1) % _tips.length;
        }
      });
      Future.delayed(const Duration(seconds: 5), _updateTip);
    }
  }

  // Fonction pour récupérer l'état de la partie
  Future<void> _fetchGameStatus() async {
    // Éviter les requêtes multiples simultanées
    if (_isCheckingGame) return;

    _isCheckingGame = true;

    if (mounted && _isManuallyReloading) {
      setState(() {
        _isManuallyReloading = true;
      });
    }

    try {
      final response = await http.get(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );

      if (response.statusCode == 200) {
        final gameData = jsonDecode(response.body);

        // Mettre à jour le nombre de challenges
        if (mounted) {
          setState(() {
            _challengeCount = gameData['challenges']?.length ?? 0;
          });
        }

        // Si nous avons 12 challenges ou que le statut est "drawing", aller à l'écran de dessin
        if (_challengeCount >= 12 || gameData['status'] == 'drawing') {
          _navigateToDrawingScreen();
        }

        print('Vérification de la partie: $_challengeCount challenges trouvés');
      } else {
        print('Erreur lors de la récupération de la partie: ${response.statusCode}');
        print('Réponse: ${response.body}');

        // Afficher une notification d'erreur
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erreur de chargement: ${response.statusCode}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      print('Exception lors de la récupération de la partie: $e');

      // Afficher une notification d'erreur
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      _isCheckingGame = false;
      if (mounted && _isManuallyReloading) {
        setState(() {
          _isManuallyReloading = false;
        });
      }
    }
  }

  // Naviguer vers l'écran de dessin
  void _navigateToDrawingScreen() {
    if (mounted) {
      // Annuler le timer pour éviter des navigations multiples
      _gameCheckTimer?.cancel();

      // Naviguer vers l'écran de dessin
      Navigator.of(context).pushReplacementNamed('/drawingScreen');
    }
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.primary.withOpacity(0.8),
              Theme.of(context).colorScheme.primary,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Titre
                const Text(
                  "Challenge Time !",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(height: 40),

                // Animation de chargement (utilisant le package)
                LoadingAnimationWidget.staggeredDotsWave(
                  color: Colors.white,
                  size: 60,
                ),

                const SizedBox(height: 30),

                // Texte d'attente avec points de suspension animés
                Column(
                  children: [
                    Text(
                      "En attente des autres joueurs" + "." * _dotCount,
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "$_challengeCount/12 challenges créés",
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(width: 8),

                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 30),


                // Conseils et astuces
                AnimatedOpacity(
                  opacity: _showTip ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 500),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Card(
                      color: Colors.white.withOpacity(0.9),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.lightbulb_outline,
                              color: Colors.amber,
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              "LE SAVIEZ-VOUS ?",
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _tips[_currentTipIndex],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 40),

                // Bouton d'annulation
                TextButton.icon(
                  icon: const Icon(Icons.arrow_back, color: Colors.white70),
                  label: const Text(
                    "Retour",
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),
                  onPressed: () {
                    // Annuler le timer avant de naviguer
                    _gameCheckTimer?.cancel();

                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}