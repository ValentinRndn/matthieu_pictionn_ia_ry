import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../data/global_data.dart' as gd;

class LoadingScreenAfterDrawing extends StatefulWidget {
  const LoadingScreenAfterDrawing({super.key});

  @override
  State<LoadingScreenAfterDrawing> createState() => _LoadingScreenAfterDrawingState();
}

class _LoadingScreenAfterDrawingState extends State<LoadingScreenAfterDrawing> {
  int _dotCount = 3;
  bool _showTip = true;
  int _currentTipIndex = 0;
  Timer? _statusCheckTimer;
  bool _isCheckingStatus = false;
  bool _alreadyNavigated = false;

  final List<String> _tips = [
    "Soyez attentif aux détails pour deviner correctement.",
    "Les combinaisons inattendues font souvent les meilleurs résultats !",
    "Pensez aux indices que votre coéquipier pourrait avoir laissés.",

  ];

  @override
  void initState() {
    super.initState();
    _updateDots();
    _updateTip();
    _startStatusCheck();
  }

  @override
  void dispose() {
    _statusCheckTimer?.cancel();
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

  void _startStatusCheck() {
    _statusCheckTimer = Timer.periodic(
      const Duration(seconds: 5),
          (_) => _checkSessionStatus(),
    );
  }

  Future<void> _checkSessionStatus() async {
    if (_isCheckingStatus || _alreadyNavigated) return;
    _isCheckingStatus = true;

    try {
      final response = await http.get(
        Uri.parse('${gd.apiBaseUrl}/game_sessions/${gd.gameId}/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );
      debugPrint('Vérification du status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final status = data['status'];
        debugPrint('Status de la session: $status');


        if(status=='guessing' && gd.nbRounds==2){
          debugPrint('Partie en mode 2 tours, passage direct aux résultats.');
          return;
        }

        if (status == 'guessing' && mounted) {
          _alreadyNavigated = true;
          _statusCheckTimer?.cancel();
          Navigator.of(context).pushReplacementNamed('/guessingScreen');
        }


        if (status == 'finished' && mounted && !_alreadyNavigated) {
          _alreadyNavigated = true;
          _statusCheckTimer?.cancel();
          Navigator.of(context).pushReplacementNamed('/result');
        }

      } else {
        debugPrint('Erreur API status: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Erreur lors de la vérification du status: $e');
    } finally {
      _isCheckingStatus = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Theme.of(context).colorScheme.primary.withOpacity(0.8),
              Theme.of(context).colorScheme.primary,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Attendez votre coéquipier...",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 40),
                LoadingAnimationWidget.staggeredDotsWave(
                  color: Colors.white,
                  size: 60,
                ),
                const SizedBox(height: 30),
                Text(
                  "En attente" + "." * _dotCount,
                  style: const TextStyle(
                    fontSize: 18,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 30),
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
                              "ASTUCE",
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
