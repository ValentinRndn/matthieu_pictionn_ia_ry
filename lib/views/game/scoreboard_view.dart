import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_theme.dart';
import '../../core/widgets/neon_button.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue des resultats finaux de la partie
class ScoreboardView extends StatefulWidget {
  const ScoreboardView({super.key});

  @override
  State<ScoreboardView> createState() => _ScoreboardViewState();
}

class _ScoreboardViewState extends State<ScoreboardView>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  List<dynamic> _challenges = [];
  int _teamCyanScore = 0;
  int _teamMagentaScore = 0;
  String _winningTeam = '';
  bool _isCyanWinner = true;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  final List<String> _funnyPhrases = [
    "L'IA a dessine, vous avez devine... plus ou moins !",
    "Merci a l'IA qui a tente de dessiner avec des resultats... varies.",
    "L'IA ne remplacera jamais les artistes, mais elle a essaye !",
    "Meme l'IA s'etonne de ce que vous avez pu deviner.",
    "Une victoire aussi predictible qu'un algorithme !",
    "L'IA a fait les dessins, mais c'est vous le spectacle !",
    "Les robots prendront peut-etre le monde, mais pas avant de mieux dessiner !",
    "Cette partie etait plus imprevisible qu'un modele sans fine-tuning !",
    "Intelligence Artificielle 0 - Intelligence Humaine 1... pour cette fois !",
  ];

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadChallenges();
  }

  void _setupAnimations() {
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.elasticOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadChallenges() async {
    try {
      final response = await http.get(
        Uri.parse(
            '${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/challenges'),
        headers: SessionManager.authHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> challenges = jsonDecode(response.body);

        int cyanScore = 0;
        int magentaScore = 0;

        for (final challenge in challenges) {
          final c = challenge as Map<String, dynamic>;

          // Resolution +50 points
          final bool solved = _isChallengeSolved(c);
          if (solved) {
            final int challengedId =
                int.tryParse(c['challenged_id'].toString()) ?? -1;
            final bool challengedInCyan =
                SessionManager.team1.contains(challengedId);

            if (challengedInCyan) {
              cyanScore += 50;
              c['score_team'] = 'cyan';
            } else {
              magentaScore += 50;
              c['score_team'] = 'magenta';
            }
            c['score_delta'] = 50;
          }

          // Malus propositions multiples: -1 par essai supplementaire
          final int proposalCount = _getProposalCount(c['proposals']);
          if (proposalCount > 1) {
            final int penalty = proposalCount - 1;
            final int challengedId =
                int.tryParse(c['challenged_id'].toString()) ?? -1;
            final bool challengedInCyan =
                SessionManager.team1.contains(challengedId);

            if (challengedInCyan) {
              cyanScore -= penalty;
              c['penalty_team'] = 'cyan';
            } else {
              magentaScore -= penalty;
              c['penalty_team'] = 'magenta';
            }
            c['penalty_proposals'] = penalty;
          }

          // Malus regeneration image: -10 par image supplementaire
          final int prevImgCount = _previousImagesCount(c['previous_images']);
          if (prevImgCount > 1) {
            final int penalty = 10 * (prevImgCount - 1);
            final int challengedId =
                int.tryParse(c['challenged_id'].toString()) ?? -1;
            final bool challengedInCyan =
                SessionManager.team1.contains(challengedId);

            if (challengedInCyan) {
              cyanScore -= penalty;
            } else {
              magentaScore -= penalty;
            }
            c['penalty_images'] = penalty;
            c['penalty_images_count'] = prevImgCount;
          }
        }

        String winningTeam;
        bool isCyanWinner;

        if (cyanScore > magentaScore) {
          winningTeam = "Equipe Cyan";
          isCyanWinner = true;
        } else if (magentaScore > cyanScore) {
          winningTeam = "Equipe Magenta";
          isCyanWinner = false;
        } else {
          winningTeam = "Egalite";
          isCyanWinner = true;
        }

        if (mounted) {
          setState(() {
            _challenges = challenges;
            _teamCyanScore = cyanScore;
            _teamMagentaScore = magentaScore;
            _winningTeam = winningTeam;
            _isCyanWinner = isCyanWinner;
            _isLoading = false;
          });

          _animController.forward();
        }
      }
    } catch (e) {
      debugPrint('[Scoreboard] Error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _isChallengeSolved(Map<String, dynamic> challenge) {
    final dynamic isResolvedRaw = challenge['is_resolved'];
    if (isResolvedRaw != null) {
      if (isResolvedRaw is bool) return isResolvedRaw;
      final String s = isResolvedRaw.toString().toLowerCase().trim();
      if (s == 'true' || s == '1') return true;
      if (s == 'false' || s == '0') return false;
    }

    // Fallback: comparer proposals avec solution
    final String expectedSolution =
        "${challenge['first_word']} ${challenge['second_word']} ${challenge['third_word']} ${challenge['fourth_word']} ${challenge['fifth_word']}"
            .toLowerCase()
            .trim();

    final proposalsData = challenge['proposals'];
    if (proposalsData == null) return false;

    try {
      List<dynamic> proposals;
      if (proposalsData is String) {
        proposals = jsonDecode(proposalsData);
      } else if (proposalsData is List) {
        proposals = proposalsData;
      } else {
        return false;
      }

      for (var p in proposals) {
        if (p.toString().toLowerCase().trim() == expectedSolution) {
          return true;
        }
      }
    } catch (_) {
      return false;
    }

    return false;
  }

  int _getProposalCount(dynamic proposals) {
    if (proposals == null) return 0;
    try {
      if (proposals is String) {
        final List<dynamic> parsed = jsonDecode(proposals);
        return parsed.length;
      } else if (proposals is List) {
        return proposals.length;
      }
    } catch (_) {
      return 0;
    }
    return 0;
  }

  int _previousImagesCount(dynamic previousImages) {
    if (previousImages == null) return 0;
    try {
      if (previousImages is String) {
        final dynamic parsed = jsonDecode(previousImages);
        if (parsed is List) return parsed.length;
        return 0;
      } else if (previousImages is List) {
        return previousImages.length;
      }
    } catch (_) {
      return previousImages
          .toString()
          .split(',')
          .where((e) => e.trim().isNotEmpty)
          .length;
    }
    return 0;
  }

  String get _randomPhrase {
    final random = Random();
    return _funnyPhrases[random.nextInt(_funnyPhrases.length)];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DarkGradientContainer(
        child: SafeArea(
          child: _isLoading ? _buildLoadingState() : _buildResultContent(),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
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
            child: const Center(
              child: CircularProgressIndicator(
                color: AppColors.textPrimary,
                strokeWidth: 3,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ShaderMask(
            shaderCallback: (bounds) =>
                AppColors.neonGradient.createShader(bounds),
            child: const Text(
              'Calcul des scores...',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultContent() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              physics: const BouncingScrollPhysics(),
              children: [
                _buildHeader(),
                const SizedBox(height: AppSpacing.lg),
                _buildScoreCard(),
                const SizedBox(height: AppSpacing.lg),
                _buildFunnyQuote(),
                const SizedBox(height: AppSpacing.lg),
                _buildChallengesList(),
              ],
            ),
          ),
          _buildBottomActions(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final Color winnerColor =
        _isCyanWinner ? AppColors.teamCyan : AppColors.teamMagenta;

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Column(
        children: [
          // Trophy icon
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  winnerColor.withOpacity(0.8),
                  winnerColor.withOpacity(0.4),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: winnerColor.withOpacity(0.5),
                  blurRadius: 40,
                  spreadRadius: 10,
                ),
              ],
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              size: 60,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Winner title
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: [winnerColor, winnerColor.withOpacity(0.7)],
            ).createShader(bounds),
            child: Text(
              _winningTeam == "Egalite"
                  ? "Egalite parfaite !"
                  : "Victoire de l'$_winningTeam !",
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreCard() {
    return GlassCard(
      padding: EdgeInsets.zero,
      hasGlow: true,
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient.scale(0.3),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.lg - 1),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.leaderboard_rounded,
                    color: AppColors.textPrimary, size: 20),
                SizedBox(width: AppSpacing.sm),
                Text(
                  'TABLEAU DES SCORES',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          // Scores
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Expanded(
                  child: _buildTeamScore(
                    'Cyan',
                    _teamCyanScore,
                    AppColors.teamCyan,
                    _isCyanWinner && _winningTeam != "Egalite",
                  ),
                ),
                Container(
                  height: 80,
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  color: AppColors.textMuted.withOpacity(0.2),
                ),
                Expanded(
                  child: _buildTeamScore(
                    'Magenta',
                    _teamMagentaScore,
                    AppColors.teamMagenta,
                    !_isCyanWinner && _winningTeam != "Egalite",
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamScore(
      String teamName, int score, Color color, bool isWinner) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isWinner)
              Icon(Icons.star_rounded, color: color, size: 16),
            if (isWinner) const SizedBox(width: 4),
            Text(
              'Equipe $teamName',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: isWinner ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
            if (isWinner) const SizedBox(width: 4),
            if (isWinner)
              Icon(Icons.star_rounded, color: color, size: 16),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          score.toString(),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 42,
            fontWeight: FontWeight.w700,
            color: color.withOpacity(isWinner ? 1.0 : 0.7),
          ),
        ),
        Text(
          'points',
          style: TextStyle(
            fontSize: 12,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildFunnyQuote() {
    return GlassCard(
      borderColor: AppColors.neonBlue.withOpacity(0.3),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.neonBlue.withOpacity(0.2),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.neonBlue,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              _randomPhrase,
              style: const TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChallengesList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: AppSpacing.sm, bottom: AppSpacing.md),
          child: Text(
            'Details des challenges',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        ..._challenges
            .map((c) => _buildChallengeCard(Map<String, dynamic>.from(c))),
      ],
    );
  }

  Widget _buildChallengeCard(Map<String, dynamic> challenge) {
    final String solution =
        "${challenge['first_word']} ${challenge['second_word']} ${challenge['third_word']} ${challenge['fourth_word']} ${challenge['fifth_word']}";

    final bool isSolved = _isChallengeSolved(challenge);

    final int challengerId =
        int.tryParse(challenge['challenger_id'].toString()) ?? -1;
    final int challengedId =
        int.tryParse(challenge['challenged_id'].toString()) ?? -1;

    final bool challengerInCyan = SessionManager.team1.contains(challengerId);
    final String challengerTeam = challengerInCyan ? 'Cyan' : 'Magenta';
    final Color challengerColor =
        challengerInCyan ? AppColors.teamCyan : AppColors.teamMagenta;

    final bool challengedInCyan = SessionManager.team1.contains(challengedId);
    final String challengedTeam = challengedInCyan ? 'Cyan' : 'Magenta';
    final Color challengedColor =
        challengedInCyan ? AppColors.teamCyan : AppColors.teamMagenta;

    final int prevImgCount = _previousImagesCount(challenge['previous_images']);
    final bool hasImagePenalty = prevImgCount > 1;
    final int proposalCount = _getProposalCount(challenge['proposals']);
    final bool hasProposalPenalty = proposalCount > 1;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isSolved
              ? AppColors.success.withOpacity(0.5)
              : AppColors.textMuted.withOpacity(0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: isSolved
                  ? AppColors.success.withOpacity(0.1)
                  : AppColors.darkSurface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.lg - 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      isSolved
                          ? Icons.check_circle_rounded
                          : Icons.panorama_rounded,
                      color: isSolved ? AppColors.success : AppColors.textMuted,
                      size: 18,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Challenge #${challenge['id']}',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                        color: isSolved
                            ? AppColors.success
                            : AppColors.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    if (isSolved)
                      Container(
                        margin: const EdgeInsets.only(right: AppSpacing.sm),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.success.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Row(
                          children: [
                            Text(
                              '+50',
                              style: TextStyle(
                                color: AppColors.success,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            SizedBox(width: 2),
                            Icon(Icons.emoji_events_rounded,
                                color: AppColors.success, size: 12),
                          ],
                        ),
                      ),
                    if (hasImagePenalty || hasProposalPenalty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Row(
                          children: [
                            Text(
                              '-${(hasImagePenalty ? 10 * (prevImgCount - 1) : 0) + (hasProposalPenalty ? proposalCount - 1 : 0)}',
                              style: const TextStyle(
                                color: AppColors.error,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.trending_down_rounded,
                                color: AppColors.error, size: 12),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Teams
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTeamTag('Propose par', challengerTeam, challengerColor),
                const Icon(Icons.arrow_forward_rounded,
                    color: AppColors.textMuted, size: 16),
                _buildTeamTag('Pour', challengedTeam, challengedColor),
              ],
            ),
          ),

          // Image
          if (challenge['image_path'] != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              height: 160,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.darkSurface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Image.network(
                  challenge['image_path'],
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.broken_image_rounded,
                            color: AppColors.textMuted, size: 32),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          challenge['prompt'] ?? 'Image non disponible',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                (loadingProgress.expectedTotalBytes ?? 1)
                            : null,
                        color: AppColors.neonPurple,
                        strokeWidth: 2,
                      ),
                    );
                  },
                ),
              ),
            ),

          // Solution
          Container(
            margin: const EdgeInsets.all(AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.neonPink.withOpacity(0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: AppColors.neonPink.withOpacity(0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.lightbulb_rounded,
                        color: AppColors.neonPink, size: 16),
                    const SizedBox(width: AppSpacing.sm),
                    const Text(
                      'A deviner :',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                        color: AppColors.neonPink,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  solution,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),

          // Proposals
          if (challenge['proposals'] != null)
            Container(
              margin: const EdgeInsets.fromLTRB(
                  AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.neonBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: AppColors.neonBlue.withOpacity(0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.chat_bubble_rounded,
                          color: AppColors.neonBlue, size: 16),
                      const SizedBox(width: AppSpacing.sm),
                      const Text(
                        'Propositions :',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          color: AppColors.neonBlue,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _formatProposals(challenge['proposals']),
                    style: const TextStyle(
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTeamTag(String label, String teamName, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        '$label $teamName',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  String _formatProposals(dynamic proposals) {
    if (proposals == null) return 'Aucune proposition';
    try {
      if (proposals is String) {
        final List<dynamic> parsed = jsonDecode(proposals);
        return parsed.join(', ');
      } else if (proposals is List) {
        return proposals.join(', ');
      }
    } catch (_) {
      return proposals.toString();
    }
    return proposals.toString();
  }

  Widget _buildBottomActions() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.darkSurface.withOpacity(0.8),
        border: Border(
          top: BorderSide(
            color: AppColors.textMuted.withOpacity(0.1),
          ),
        ),
      ),
      child: NeonButton(
        label: 'Retour au menu',
        icon: Icons.home_rounded,
        onPressed: () {
          Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
        },
      ),
    );
  }
}
