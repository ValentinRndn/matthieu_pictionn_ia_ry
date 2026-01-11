import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue d'attente apres le dessin
class SyncAfterCanvasView extends StatefulWidget {
  const SyncAfterCanvasView({super.key});

  @override
  State<SyncAfterCanvasView> createState() => _SyncAfterCanvasViewState();
}

class _SyncAfterCanvasViewState extends State<SyncAfterCanvasView>
    with SingleTickerProviderStateMixin {
  int _dotCount = 1;
  bool _showTip = true;
  int _currentTipIndex = 0;
  Timer? _statusCheckTimer;
  bool _isCheckingStatus = false;
  bool _alreadyNavigated = false;

  late AnimationController _animController;
  late Animation<double> _pulseAnimation;

  final List<String> _tips = [
    "Soyez attentif aux details pour deviner correctement.",
    "Les combinaisons inattendues font souvent les meilleurs resultats !",
    "Pensez aux indices que votre coequipier pourrait avoir laisses.",
    "Regardez l'ensemble plutot que les details.",
    "Faites confiance a votre intuition !",
  ];

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _updateDots();
    _updateTip();
    _startStatusCheck();
  }

  void _setupAnimations() {
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _statusCheckTimer?.cancel();
    _animController.dispose();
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
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/status'),
        headers: SessionManager.authHeaders,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final status = data['status'];

        if (status == 'guessing' && SessionManager.nbRounds == 2) {
          return;
        }

        if (status == 'guessing' && mounted && !_alreadyNavigated) {
          _alreadyNavigated = true;
          _statusCheckTimer?.cancel();
          Navigator.of(context).pushReplacementNamed('/guess');
        }

        if (status == 'finished' && mounted && !_alreadyNavigated) {
          _alreadyNavigated = true;
          _statusCheckTimer?.cancel();
          Navigator.of(context).pushReplacementNamed('/scoreboard');
        }
      }
    } catch (e) {
      debugPrint('[SyncAfterCanvas] Error: $e');
    } finally {
      _isCheckingStatus = false;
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
                  _buildAnimatedIcon(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildTitle(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildWaitingIndicator(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildTipCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedIcon() {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnimation.value,
          child: Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  AppColors.neonPink.withOpacity(0.8),
                  AppColors.neonPurple.withOpacity(0.8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.neonPink.withOpacity(0.4),
                  blurRadius: 40,
                  spreadRadius: 15,
                ),
              ],
            ),
            child: const Icon(
              Icons.people_rounded,
              size: 70,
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
          shaderCallback: (bounds) => LinearGradient(
            colors: [AppColors.neonPink, AppColors.neonPurple],
          ).createShader(bounds),
          child: const Text(
            'Attendez votre coequipier',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'En attente${'.' * _dotCount}',
          style: const TextStyle(
            fontSize: 16,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildWaitingIndicator() {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderColor: AppColors.neonPink.withOpacity(0.3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.neonPink,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          const Text(
            'Synchronisation en cours...',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: AppColors.textSecondary,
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
                  child: const Icon(Icons.tips_and_updates_rounded, color: AppColors.neonBlue, size: 20),
                ),
                const SizedBox(width: AppSpacing.md),
                const Text(
                  'ASTUCE',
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
}
