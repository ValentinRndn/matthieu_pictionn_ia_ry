import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_theme.dart';
import '../../core/widgets/neon_button.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue du lobby d'attente des joueurs
class LobbyView extends StatefulWidget {
  const LobbyView({super.key});

  @override
  State<LobbyView> createState() => _LobbyViewState();
}

class _LobbyViewState extends State<LobbyView> {
  Timer? _refreshTimer;
  bool _isLoading = true;
  List<Map<String, dynamic>> _teamCyan = [];
  List<Map<String, dynamic>> _teamMagenta = [];

  @override
  void initState() {
    super.initState();
    _loadPlayers();
    _startRefreshTimer();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _startRefreshTimer() {
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadPlayers(),
    );
  }

  Future<void> _loadPlayers() async {
    try {
      final response = await http.get(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}'),
        headers: SessionManager.authHeaders,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final players = data['players'] as List<dynamic>? ?? [];

        final cyan = <Map<String, dynamic>>[];
        final magenta = <Map<String, dynamic>>[];

        for (final player in players) {
          final p = player as Map<String, dynamic>;
          if (p['color'] == 'blue' || p['color'] == 'cyan') {
            cyan.add(p);
          } else {
            magenta.add(p);
          }
        }

        if (mounted) {
          setState(() {
            _teamCyan = cyan;
            _teamMagenta = magenta;
            _isLoading = false;
          });

          // Verifier si la partie peut commencer
          if (data['status'] == 'playing' || data['status'] == 'drawing') {
            _navigateToGame();
          }
        }
      }
    } catch (e) {
      debugPrint('[Lobby] Error loading players: $e');
    }
  }

  void _navigateToGame() {
    _refreshTimer?.cancel();
    Navigator.of(context).pushReplacementNamed('/challenge-builder');
  }

  Future<void> _setReady() async {
    try {
      await http.post(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/ready'),
        headers: SessionManager.authHeaders,
      );
      _loadPlayers();
    } catch (e) {
      debugPrint('[Lobby] Error setting ready: $e');
    }
  }

  Future<void> _leaveGame() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        title: const Text(
          'Quitter la partie ?',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: const Text(
          'Voulez-vous vraiment quitter cette partie ?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitter', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      Navigator.of(context).pushReplacementNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _leaveGame,
        ),
        title: Text('Partie #${SessionManager.gameId}'),
      ),
      body: DarkGradientContainer(
        child: SafeArea(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.neonPurple),
                )
              : _buildContent(),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          // Titre
          const Text(
            'Salle d\'attente',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${_teamCyan.length + _teamMagenta.length} joueurs connectes',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Equipes
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _buildTeamCard(
                    'Equipe Cyan',
                    _teamCyan,
                    AppColors.teamCyan,
                    true,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _buildTeamCard(
                    'Equipe Magenta',
                    _teamMagenta,
                    AppColors.teamMagenta,
                    false,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Actions
          NeonButton(
            label: 'Pret !',
            icon: Icons.check_rounded,
            onPressed: _setReady,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'En attente que tous les joueurs soient prets...',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamCard(
    String title,
    List<Map<String, dynamic>> players,
    Color color,
    bool isCyan,
  ) {
    return GlassCard(
      borderColor: color.withOpacity(0.5),
      hasGlow: true,
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: isCyan
                  ? AppColors.teamCyanGradient
                  : AppColors.teamMagentaGradient,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.lg - 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.groups_rounded, color: AppColors.darkBackground, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkBackground,
                  ),
                ),
              ],
            ),
          ),
          // Players list
          Expanded(
            child: players.isEmpty
                ? Center(
                    child: Text(
                      'En attente...',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    itemCount: players.length,
                    itemBuilder: (context, index) {
                      final player = players[index];
                      final isReady = player['is_ready'] == true;
                      final isMe = player['id'] == SessionManager.playerId;

                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: isMe
                              ? color.withOpacity(0.1)
                              : AppColors.darkCard.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: isMe
                              ? Border.all(color: color.withOpacity(0.3))
                              : null,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isReady
                                  ? Icons.check_circle_rounded
                                  : Icons.hourglass_empty_rounded,
                              color: isReady ? AppColors.success : AppColors.textMuted,
                              size: 18,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                player['name'] ?? 'Joueur',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: isMe ? FontWeight.w600 : FontWeight.normal,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isMe)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'Vous',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          // Count
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Text(
              '${players.length} joueur${players.length > 1 ? 's' : ''}',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
