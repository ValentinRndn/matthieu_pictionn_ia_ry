import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/neon_button.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue de chargement du profil utilisateur
class ProfileLoaderView extends StatefulWidget {
  const ProfileLoaderView({super.key});

  @override
  State<ProfileLoaderView> createState() => _ProfileLoaderViewState();
}

class _ProfileLoaderViewState extends State<ProfileLoaderView>
    with SingleTickerProviderStateMixin {
  String? _error;
  bool _isLoading = true;

  late AnimationController _animController;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadProfile();
  }

  void _setupAnimations() {
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      if (SessionManager.token.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        SessionManager.token = prefs.getString('appToken') ?? '';
      }

      if (SessionManager.token.isEmpty) {
        _navigateToLogin();
        return;
      }

      final response = await http.get(
        Uri.parse('${SessionManager.apiBaseUrl}/me'),
        headers: SessionManager.authHeaders,
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        SessionManager.playerId = data['id'] ?? 0;
        SessionManager.playerName = data['name'] ?? '';
        Navigator.of(context).pushReplacementNamed('/home');
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        await SessionManager.clearToken();
        _navigateToLogin();
      } else {
        setState(() {
          _error = 'Impossible de charger votre profil (${response.statusCode})';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erreur reseau: $e';
        _isLoading = false;
      });
    }
  }

  void _navigateToLogin() {
    Navigator.of(context).pushReplacementNamed('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DarkGradientContainer(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: _isLoading ? _buildLoadingState() : _buildErrorState(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Logo anime
        AnimatedBuilder(
          animation: _pulseAnim,
          builder: (context, child) {
            return Transform.scale(
              scale: _pulseAnim.value,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.primaryGradient,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.neonPurple.withOpacity(0.5),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.person_rounded,
                  size: 70,
                  color: AppColors.textPrimary,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.xl),
        // Indicateur de chargement
        SizedBox(
          width: 200,
          child: LinearProgressIndicator(
            backgroundColor: AppColors.darkCard,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.neonPurple),
            minHeight: 4,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text(
          'Chargement du profil...',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState() {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      hasGlow: true,
      borderColor: AppColors.error.withOpacity(0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.error,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          NeonButton(
            label: 'Reessayer',
            icon: Icons.refresh_rounded,
            onPressed: () {
              setState(() {
                _error = null;
                _isLoading = true;
              });
              _loadProfile();
            },
          ),
          const SizedBox(height: AppSpacing.md),
          NeonButton(
            label: 'Se reconnecter',
            icon: Icons.login_rounded,
            isPrimary: false,
            glowColor: AppColors.neonBlue,
            onPressed: () async {
              await SessionManager.clearToken();
              _navigateToLogin();
            },
          ),
        ],
      ),
    );
  }
}
