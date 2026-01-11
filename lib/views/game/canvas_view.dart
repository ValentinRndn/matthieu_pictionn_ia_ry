import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_theme.dart';
import '../../core/widgets/neon_button.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue de generation d'images par IA
class CanvasView extends StatefulWidget {
  const CanvasView({super.key});

  @override
  State<CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends State<CanvasView> {
  final TextEditingController _promptController = TextEditingController();

  bool _isFirstGeneration = true;
  int _generateCount = 0;
  String? _generatedImageUrl;
  bool _isGenerating = false;
  bool _isSending = false;
  bool _isLoadingChallenge = true;

  Map<String, dynamic>? _currentChallenge;

  // Chrono
  int _remainingSeconds = 300;
  Timer? _timer;

  String get _formattedTime {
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

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        _handleTimeUp();
      }
    });
  }

  void _handleTimeUp() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        title: const Text('Temps ecoule !', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'Vous devez envoyer votre dessin.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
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
    setState(() => _isLoadingChallenge = true);

    try {
      final response = await http.get(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/myChallenges'),
        headers: SessionManager.authHeaders,
      );

      final body = jsonDecode(response.body);

      if (response.statusCode == 400 && body['message'] == 'Game session is not in the drawing phase') {
        if (mounted) Navigator.of(context).pushReplacementNamed('/guess');
        return;
      }

      if (response.statusCode == 200) {
        final data = body as List<dynamic>;
        final challengesWithoutPrompt = data
            .where((c) => c['prompt'] == null)
            .map((c) => c as Map<String, dynamic>)
            .toList();

        if (challengesWithoutPrompt.isNotEmpty) {
          setState(() {
            _currentChallenge = challengesWithoutPrompt.first;
            _isLoadingChallenge = false;
          });
          _startTimer();
        } else {
          setState(() => _isLoadingChallenge = false);
          _checkSessionStatus();
        }
      } else {
        throw Exception('Echec de la recuperation du challenge: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => _isLoadingChallenge = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur challenge: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _generateImage() async {
    if (_promptController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saisissez un prompt pour generer une image')),
      );
      return;
    }

    if (_generateCount >= 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Limite de 2 generations atteinte')),
      );
      return;
    }

    if (!_isFirstGeneration) {
      // Penalite de regeneration: -10 points pour l'equipe
      SessionManager.scoreCyan -= 10; // TODO: determiner l'equipe du joueur
    }
    _isFirstGeneration = false;

    setState(() => _isGenerating = true);

    try {
      final response = await http.post(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/challenges/${_currentChallenge!['id']}/draw'),
        headers: SessionManager.authHeaders,
        body: jsonEncode({
          'prompt': _promptController.text,
          'real': false,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _generatedImageUrl = data['image_path'];
          _generateCount++;
          _isGenerating = false;
        });
      } else if (response.statusCode == 400) {
        final data = jsonDecode(response.body);
        setState(() => _isGenerating = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erreur: ${data['message']}'), backgroundColor: AppColors.error),
          );
        }
      } else {
        throw Exception('Echec de la generation: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => _isGenerating = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _sendImage() async {
    if (_generatedImageUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Generez d\'abord une image')),
      );
      return;
    }

    setState(() => _isSending = true);

    try {
      _generatedImageUrl = null;
      _promptController.clear();
      _generateCount = 0;
      _isFirstGeneration = true;

      await _loadChallenge();

      setState(() {
        _isSending = false;
        _remainingSeconds = 300;
      });

      if (_currentChallenge == null) {
        _checkSessionStatus();
      }
    } catch (e) {
      setState(() => _isSending = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _checkSessionStatus() async {
    try {
      final response = await http.get(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/status'),
        headers: SessionManager.authHeaders,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final status = data['status'];
        final timerFinished = data['timer_finished'] ?? false;

        if (mounted) {
          if (status == 'guessing' || timerFinished) {
            Navigator.of(context).pushReplacementNamed('/guess');
          } else {
            Navigator.of(context).pushReplacementNamed('/sync-after-canvas');
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Creez votre dessin'),
        automaticallyImplyLeading: false,
        actions: [
          _buildTimer(),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      body: DarkGradientContainer(
        child: SafeArea(
          child: _isLoadingChallenge ? _buildLoadingState() : _buildContent(),
        ),
      ),
    );
  }

  Widget _buildTimer() {
    final isUrgent = _remainingSeconds < 60;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: isUrgent ? AppColors.error.withOpacity(0.8) : AppColors.darkCard,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: isUrgent ? AppColors.error : AppColors.neonPurple.withOpacity(0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_rounded,
            size: 18,
            color: isUrgent ? AppColors.textPrimary : AppColors.neonPurple,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            _formattedTime,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppColors.neonPurple),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Chargement du challenge...',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_currentChallenge == null) {
      return Center(
        child: GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 64),
              const SizedBox(height: AppSpacing.lg),
              const Text(
                'Tous vos challenges sont termines !',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 18),
              ),
              const SizedBox(height: AppSpacing.lg),
              NeonButton(
                label: 'Continuer',
                icon: Icons.arrow_forward_rounded,
                onPressed: _checkSessionStatus,
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildChallengeCard(),
          const SizedBox(height: AppSpacing.lg),
          _buildImageArea(),
          const SizedBox(height: AppSpacing.lg),
          _buildPromptArea(),
          const SizedBox(height: AppSpacing.lg),
          _buildActionButtons(),
        ],
      ),
    );
  }

  Widget _buildChallengeCard() {
    final challenge = _currentChallenge!;
    final phrase = '${challenge['first_word'] ?? ''} ${challenge['second_word'] ?? ''} '
        '${challenge['third_word'] ?? ''} ${challenge['fourth_word'] ?? ''} '
        '${challenge['fifth_word'] ?? ''}'.trim();

    return GlassCard(
      borderColor: AppColors.neonBlue.withOpacity(0.5),
      hasGlow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.neonBlue.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: AppColors.neonBlue, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
              const Text(
                'Votre challenge',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            phrase,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: AppColors.neonBlue,
            ),
          ),
          if (challenge['forbidden_words'] != null) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Icon(Icons.block_rounded, color: AppColors.error.withOpacity(0.8), size: 16),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Mots interdits: ${challenge['forbidden_words']}',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.error.withOpacity(0.9),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildImageArea() {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Container(
        height: 280,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: _isGenerating
            ? _buildGeneratingState()
            : _generatedImageUrl != null
                ? _buildGeneratedImage()
                : _buildEmptyState(),
      ),
    );
  }

  Widget _buildGeneratingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              color: AppColors.neonPurple,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Generation en cours...',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'L\'IA cree votre image',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneratedImage() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Image.network(
        _generatedImageUrl!,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: CircularProgressIndicator(
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                  : null,
              color: AppColors.neonPurple,
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 48),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Erreur de chargement',
                style: TextStyle(color: AppColors.error),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.image_outlined, size: 64, color: AppColors.textMuted),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Saisissez un prompt et generez',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildPromptArea() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_rounded, color: AppColors.neonPink, size: 20),
              const SizedBox(width: AppSpacing.sm),
              const Text(
                'Prompt pour l\'IA',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.neonPink.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  '${2 - _generateCount} essais',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.neonPink,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _promptController,
            maxLines: 3,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Decrivez l\'image que vous souhaitez generer...',
              hintStyle: TextStyle(color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.darkCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide(color: AppColors.neonPink.withOpacity(0.5)),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Soyez precis pour obtenir le meilleur resultat.',
            style: TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: NeonButton(
            label: 'Generer',
            icon: Icons.auto_awesome_rounded,
            isPrimary: false,
            glowColor: AppColors.neonBlue,
            isLoading: _isGenerating,
            onPressed: (_isGenerating || _isSending) ? null : _generateImage,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: NeonButton(
            label: 'Envoyer',
            icon: Icons.send_rounded,
            isLoading: _isSending,
            onPressed: (_isGenerating || _isSending || _generatedImageUrl == null)
                ? null
                : _sendImage,
          ),
        ),
      ],
    );
  }
}
