import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_theme.dart';
import '../../core/widgets/neon_button.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue pour deviner les challenges
class GuessView extends StatefulWidget {
  const GuessView({super.key});

  @override
  State<GuessView> createState() => _GuessViewState();
}

class _GuessViewState extends State<GuessView> {
  final TextEditingController _answerController = TextEditingController();

  int _remainingSeconds = 180;
  Timer? _timer;

  bool _isLoading = true;
  bool _isSubmitting = false;
  List<dynamic> _challenges = [];
  int _currentChallengeIndex = 0;
  int _teamScore = 0;

  final List<String> _funQuestions = [
    "Qu'est-ce que ce dessin vous inspire ?",
    "Que voyez-vous dans cette image ?",
    "Quel est le concept cache dans ce dessin ?",
    "Pouvez-vous deviner ce que l'artiste a voulu representer ?",
    "Faites travailler votre imagination... Qu'est-ce que c'est ?",
    "Regardez bien tous les details. Que represente cette image ?",
  ];

  String get _formattedTime {
    final minutes = (_remainingSeconds / 60).floor();
    final seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _loadChallenges();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _answerController.dispose();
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
          'Passez au challenge suivant.',
          style: TextStyle(color: AppColors.textSecondary),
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

  Future<void> _loadChallenges() async {
    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/myChallengesToGuess'),
        headers: SessionManager.authHeaders,
      );

      final body = jsonDecode(response.body);

      if (response.statusCode == 400 && body['message'] == 'Game session is not in the guessing phase') {
        if (mounted) Navigator.of(context).pushReplacementNamed('/sync-after-canvas');
        return;
      }

      if (response.statusCode == 200) {
        setState(() {
          _challenges = body ?? [];
          _isLoading = false;
        });
        _resetTimer();
      } else {
        throw Exception('Echec du chargement: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  String _normalize(String s) {
    final lower = s.trim().toLowerCase();
    const from = 'àâäáãåçèéêëìíîïñòóôöõùúûüýÿ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyy';
    String out = '';
    for (int i = 0; i < lower.length; i++) {
      final ch = lower[i];
      final idx = from.indexOf(ch);
      out += idx >= 0 ? to[idx] : ch;
    }
    return out;
  }

  Map<String, dynamic> _validateAnswer(String answer) {
    final currentChallenge = _challenges[_currentChallengeIndex];

    final expectedWords = [
      _normalize(currentChallenge['second_word'] ?? ''),
      _normalize(currentChallenge['fifth_word'] ?? ''),
    ];

    final forbiddenWords = (currentChallenge['forbidden_words'] is String)
        ? (jsonDecode(currentChallenge['forbidden_words']) as List<dynamic>)
            .map((word) => _normalize(word.toString()))
            .toList()
        : (currentChallenge['forbidden_words'] as List<dynamic>?)
                ?.map((word) => _normalize(word.toString()))
                .toList() ??
            [];

    final normalizedAnswer = _normalize(answer);
    final answerWords = normalizedAnswer.split(RegExp(r'\s+'));

    final correctWords = <String>[];
    final forbiddenWordsInAnswer = <String>[];

    for (final word in answerWords) {
      if (expectedWords.contains(word)) {
        correctWords.add(word);
      } else if (forbiddenWords.contains(word)) {
        forbiddenWordsInAnswer.add(word);
      }
    }

    final isValid = correctWords.length == expectedWords.length && forbiddenWordsInAnswer.isEmpty;

    return {
      'isValid': isValid,
      'correctWords': correctWords,
      'forbiddenWords': forbiddenWordsInAnswer,
    };
  }

  Future<void> _submitAnswer() async {
    if (_answerController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saisissez une reponse')),
      );
      return;
    }

    if (_challenges.isEmpty || _currentChallengeIndex >= _challenges.length) return;

    final validationResult = _validateAnswer(_answerController.text);

    if (!validationResult['isValid']) {
      setState(() => _teamScore -= 1);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Reponse incorrecte. Mots corrects: ${(validationResult['correctWords'] as List).join(', ')}',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final currentChallenge = _challenges[_currentChallengeIndex];

      final response = await http.post(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/challenges/${currentChallenge['id']}/answer'),
        headers: SessionManager.authHeaders,
        body: jsonEncode({'answer': _answerController.text}),
      );

      if (response.statusCode == 200) {
        _answerController.clear();
        setState(() => _teamScore += 50);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bonne reponse ! +50 points'),
            backgroundColor: AppColors.success,
          ),
        );

        _moveToNextChallenge();
      } else {
        throw Exception('Echec de l\'envoi: ${response.statusCode}');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
      );
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _moveToNextChallenge() {
    if (_currentChallengeIndex < _challenges.length - 1) {
      setState(() {
        _currentChallengeIndex++;
        SessionManager.nbRounds = _currentChallengeIndex;
      });
      _resetTimer();
    } else {
      _showCompletionDialog();
    }
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() => _remainingSeconds = 180);
    _startTimer();
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        title: const Text('Termine !', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'Vous avez repondu a tous les challenges.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushReplacementNamed('/sync-after-canvas');
            },
            child: const Text('Continuer'),
          ),
        ],
      ),
    );
  }

  String get _randomFunQuestion {
    return _funQuestions[_currentChallengeIndex % _funQuestions.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Devinez le dessin'),
        automaticallyImplyLeading: false,
        actions: [
          _buildTimer(),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      body: DarkGradientContainer(
        child: SafeArea(
          child: _isLoading
              ? _buildLoadingState()
              : _challenges.isEmpty
                  ? _buildEmptyState()
                  : _buildChallengeView(),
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
            style: const TextStyle(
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
    return const Center(
      child: CircularProgressIndicator(color: AppColors.neonPurple),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: GlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sentiment_satisfied_rounded, size: 64, color: AppColors.textMuted),
            const SizedBox(height: AppSpacing.lg),
            const Text(
              'Aucun challenge a deviner',
              style: TextStyle(color: AppColors.textPrimary, fontSize: 18),
            ),
            const SizedBox(height: AppSpacing.lg),
            NeonButton(
              label: 'Rafraichir',
              icon: Icons.refresh_rounded,
              onPressed: _loadChallenges,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChallengeView() {
    if (_currentChallengeIndex >= _challenges.length) {
      return const Center(child: Text('Tous les challenges sont termines'));
    }

    final challenge = _challenges[_currentChallengeIndex];

    return Column(
      children: [
        _buildProgressBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildQuestionCard(),
                const SizedBox(height: AppSpacing.lg),
                _buildImageCard(challenge),
                const SizedBox(height: AppSpacing.lg),
                _buildPhraseCard(challenge),
                const SizedBox(height: AppSpacing.lg),
                _buildAnswerInput(),
                const SizedBox(height: AppSpacing.lg),
                _buildActionButtons(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        border: Border(bottom: BorderSide(color: AppColors.darkCard)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Challenge ${_currentChallengeIndex + 1}/${_challenges.length}',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(
              '$_teamScore pts',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard() {
    return GlassCard(
      borderColor: AppColors.neonPink.withOpacity(0.5),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.neonPink.withOpacity(0.2),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(Icons.help_outline_rounded, color: AppColors.neonPink, size: 24),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              _randomFunQuestion,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppColors.neonPink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageCard(Map<String, dynamic> challenge) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Container(
        height: 260,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: challenge['image_path'] != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: Image.network(
                  challenge['image_path'],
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
                        Text('Erreur de chargement', style: TextStyle(color: AppColors.error)),
                      ],
                    ),
                  ),
                ),
              )
            : Center(
                child: Icon(Icons.image_not_supported_rounded, size: 64, color: AppColors.textMuted),
              ),
      ),
    );
  }

  Widget _buildPhraseCard(Map<String, dynamic> challenge) {
    return GlassCard(
      borderColor: AppColors.neonBlue.withOpacity(0.5),
      hasGlow: true,
      child: Column(
        children: [
          const Text(
            'Completez la phrase :',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            "${challenge['first_word']} ____ ${challenge['third_word']} ${challenge['fourth_word']} ____",
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.neonBlue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerInput() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Votre reponse',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _answerController,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Tapez les deux mots manquants...',
              hintStyle: TextStyle(color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.darkCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide(color: AppColors.neonPurple.withOpacity(0.5)),
              ),
              suffixIcon: IconButton(
                icon: const Icon(Icons.send_rounded, color: AppColors.neonPurple),
                onPressed: _isSubmitting ? null : _submitAnswer,
              ),
            ),
            onSubmitted: (_) => _submitAnswer(),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Astuce: Devinez les deux mots manquants dans la phrase',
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
    return Column(
      children: [
        NeonButton(
          label: 'Soumettre ma reponse',
          icon: Icons.check_rounded,
          isLoading: _isSubmitting,
          onPressed: _isSubmitting ? null : _submitAnswer,
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton.icon(
          onPressed: _isSubmitting ? null : () => _showSkipDialog(),
          icon: const Icon(Icons.skip_next_rounded, color: AppColors.textMuted),
          label: const Text('Passer ce challenge', style: TextStyle(color: AppColors.textMuted)),
        ),
      ],
    );
  }

  void _showSkipDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        title: const Text('Passer ce challenge ?', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'Voulez-vous vraiment passer sans repondre ?',
          style: TextStyle(color: AppColors.textSecondary),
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
            child: const Text('Passer', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}
