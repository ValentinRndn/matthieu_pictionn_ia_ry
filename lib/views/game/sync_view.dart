import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue d'attente pendant la creation des challenges
class SyncView extends StatefulWidget {
  const SyncView({super.key});

  @override
  State<SyncView> createState() => _SyncViewState();
}

class _SyncViewState extends State<SyncView> with SingleTickerProviderStateMixin {
  int _dotCount = 1;
  bool _showTip = true;
  int _currentTipIndex = 0;
  Timer? _gameCheckTimer;
  bool _isCheckingGame = false;
  int _challengeCount = 0;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  final List<String> _tips = [
    "Utilisez des mots specifiques pour rendre le challenge plus interessant !",
    "Choisissez des mots interdits qui viennent naturellement a l'esprit.",
    "N'hesitez pas a etre creatif dans vos descriptions !",
    "Pensez a des situations improbables pour plus de fun.",
    "Les mots interdits les plus evidents sont souvent les plus efficaces.",
    "Un bon challenge doit etre difficile mais pas impossible.",
    "Les combinaisons inattendues font souvent les meilleurs challenges !",
  ];

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _updateDots();
    _updateTip();
    _fetchGameStatus();
    _gameCheckTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _fetchGameStatus(),
    );
  }

  void _setupAnimations() {
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _gameCheckTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _updateDots() {
    if (mounted) {
      setState(() => _dotCount = (_dotCount % 3) + 1);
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

  Future<void> _fetchGameStatus() async {
    if (_isCheckingGame) return;
    _isCheckingGame = true;

    try {
      final response = await http.get(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}'),
        headers: SessionManager.authHeaders,
      );

      if (response.statusCode == 200) {
        final gameData = jsonDecode(response.body);

        if (mounted) {
          setState(() {
            _challengeCount = gameData['challenges']?.length ?? 0;
          });
        }

        if (_challengeCount >= 12 || gameData['status'] == 'drawing') {
          _navigateToDrawing();
        }
      }
    } catch (e) {
      debugPrint('[SyncView] Error: $e');
    } finally {
      _isCheckingGame = false;
    }
  }

  void _navigateToDrawing() {
    if (mounted) {
      _gameCheckTimer?.cancel();
      Navigator.of(context).pushReplacementNamed('/canvas');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DarkGradientContainer(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildAnimatedLogo(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildTitle(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildProgressIndicator(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildTipCard(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildBackButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedLogo() {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnimation.value,
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.primaryGradient,
              boxShadow: [
                BoxShadow(
                  color: AppColors.neonPurple.withOpacity(0.5),
                  blurRadius: 30,
                  spreadRadius: 10,
                ),
              ],
            ),
            child: const Icon(
              Icons.hourglass_top_rounded,
              size: 60,
              color: AppColors.textPrimary,
            ),
          ),
        );
      },
    );
  }

  Widget _buildTitle() {
    return Column(
      children: [
        ShaderMask(
          shaderCallback: (bounds) => AppColors.neonGradient.createShader(bounds),
          child: const Text(
            'Challenge Time !',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'En attente des autres joueurs${'.' * _dotCount}',
          style: const TextStyle(
            fontSize: 16,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressIndicator() {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.group_rounded, color: AppColors.neonBlue, size: 24),
              const SizedBox(width: AppSpacing.md),
              Text(
                '$_challengeCount/12 challenges crees',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: LinearProgressIndicator(
              value: _challengeCount / 12,
              backgroundColor: AppColors.darkCard,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.neonPurple),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTipCard() {
    return AnimatedOpacity(
      opacity: _showTip ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 500),
      child: GlassCard(
        borderColor: AppColors.neonBlue.withOpacity(0.3),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.neonBlue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: const Icon(Icons.lightbulb_rounded, color: AppColors.neonBlue, size: 20),
                ),
                const SizedBox(width: AppSpacing.md),
                const Text(
                  'LE SAVIEZ-VOUS ?',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: AppColors.neonBlue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              _tips[_currentTipIndex],
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return TextButton.icon(
      onPressed: () => Navigator.of(context).pushReplacementNamed('/home'),
      icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textMuted),
      label: const Text(
        'Retour au menu',
        style: TextStyle(color: AppColors.textMuted),
      ),
    );
  }
}
