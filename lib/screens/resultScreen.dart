import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../data/global_data.dart' as gd;
import 'dart:math';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  List<dynamic> _challenges = [];
  int _team1Score = 0;
  int _team2Score = 0;
  String _winningTeam = '';
  Color _winningColor = Colors.white;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;



  // Liste de phrases amusantes sur l'IA
  final List<String> _funnyAiPhrases = [
    "L'IA a dessiné, vous avez deviné... plus ou moins !",
    "Merci à l'IA qui a tenté de dessiner des poules sur des murs avec... des résultats variés.",
    "L'IA ne remplacera jamais les artistes, mais elle a clairement essayé aujourd'hui !",
    "Même l'IA s'étonne de ce que vous avez pu deviner à partir de ses dessins.",
    "Une victoire aussi prédictible qu'un algorithme de recommandation YouTube !",
    "L'IA a fait les dessins, mais c'est vous qui avez fait le spectacle !",
    "Si l'IA avait des sentiments, elle serait impressionnée par votre perspicacité... ou confuse par vos réponses.",
    "Les robots prendront peut-être le monde, mais pas avant d'apprendre à mieux dessiner !",
    "Cette partie était plus imprévisible que les résultats d'un modèle de langage sans fine-tuning !",
    "Intelligence Artificielle 0 - Intelligence Humaine 1... pour cette fois !",
  ];



  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadChallenges();
  }

  void _setupAnimations() {
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadChallenges() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final url = '${gd.apiBaseUrl}/game_sessions/${gd.gameId}/challenges';
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );


      debugPrint('Fetching challenges from: $url');
      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      if (response.statusCode == 200) {
        final List<dynamic> challenges = jsonDecode(response.body);
        debugPrint('Nombre total de challenges: ${challenges.length}');

        int team1Score = 0;
        int team2Score = 0;

        for (var i = 0; i < challenges.length; i++) {
          final challenge = challenges[i] as Map<String, dynamic>;
          debugPrint('Analyse du challenge #${challenge['id']}');

          // 1) Résolution +50 points
          bool solved = _isChallengeSolved(challenge);
          if (solved) {
            final int challengerId = int.tryParse(challenge['challenger_id'].toString()) ?? -1;
            final int challengedId = int.tryParse(challenge['challenged_id'].toString()) ?? -1;

            bool challengedInTeam1 = gd.team1.contains(challengedId);

            if (challengedInTeam1) {
              team1Score += 50;
              debugPrint('Challenge #${challenge['id']} résolu: +50 pour équipe bleue');
              challenge['score_delta'] = (challenge['score_delta'] ?? 0) + 50;
              challenge['score_team'] = 'team1';
              debugPrint('Score équipe bleue mis à jour: $team1Score');
            } else {
              team2Score += 50;
              debugPrint('Challenge #${challenge['id']} résolu: +100 pour équipe rouge');
              challenge['score_delta'] = (challenge['score_delta'] ?? 0) + 50;
              challenge['score_team'] = 'team2';
              debugPrint('Score équipe rouge mis à jour: $team2Score');
            }
          }

          // 2) Malus previous_images: −50 si > 1 image
          debugPrint('Id de la game: ${gd.gameId}, Challenge ID: ${challenge['id']}');
          final prevImagesCount = _previousImagesCount(challenge['previous_images']);
          final int proposalCount = challenge['proposals'] != null
              ? (challenge['proposals'] is String
                  ? (jsonDecode(challenge['proposals']) as List).length
                  : (challenge['proposals'] as List).length)
              : 0;
          debugPrint('Challenge #${challenge['id']} - Nombre de propositions: $proposalCount');

          if(proposalCount >1){

            final int penaltyProposals = proposalCount-1;
            final int challengedId = int.tryParse(challenge['challenged_id'].toString()) ?? -1;
            final bool challengedInTeam1 = gd.team1.contains(challengedId);
            if (challengedInTeam1) {
              team1Score -= penaltyProposals;
              challenge['penalty_team'] = 'team1';
            } else {
              team2Score -= penaltyProposals;
              challenge['penalty_team'] = 'team2';
            }

          }

          debugPrint('Challenge #${challenge['id']} - Images précédentes: $prevImagesCount, Propositions: $proposalCount');
          if (prevImagesCount > 1) {
            final int penalty = 10 * (prevImagesCount-1);

            final int challengedId = int.tryParse(challenge['challenged_id'].toString()) ?? -1;
            final bool challengedInTeam1 = gd.team1.contains(challengedId);

            if (challengedInTeam1) {
              team1Score -= penalty;
              challenge['penalty_team'] = 'team1';
            } else {
              team2Score -= penalty;
              challenge['penalty_team'] = 'team2';
            }

            challenge['penalty_reason'] = 'previous_images';
            challenge['penalty_images_count'] = prevImagesCount;
            challenge['penalty_value'] = -penalty;

            debugPrint('Challenge #${challenge['id']} malus −50 x $prevImagesCount = −$penalty '
                'appliqué à ${challengedInTeam1 ? 'équipe bleue' : 'équipe rouge'}');
          }
        }

        debugPrint('Score final - Équipe Bleue: $team1Score, Équipe Rouge: $team2Score');

        String winningTeam;
        Color winningColor;

        if (team1Score > team2Score) {
          winningTeam = "équipe bleue";
          winningColor = Color(gd.team1ColorValue);
        } else if (team2Score > team1Score) {
          winningTeam = "équipe rouge";
          winningColor = Color(gd.team2ColorValue);
        } else {
          winningTeam = "Égalité";
          winningColor = Colors.purple;
        }

        setState(() {
          _challenges = challenges;
          _team1Score = team1Score;
          _team2Score = team2Score;
          _winningTeam = winningTeam;
          _winningColor = winningColor;
          _isLoading = false;
        });

        _animationController.forward();
      } else {
        throw Exception('Échec du chargement des challenges: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Exception: $e');
      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e')),
      );
    }
  }

  bool _isChallengeSolved(Map<String, dynamic> challenge) {
    // 1) Si l’API fournit is_resolved, on l’utilise en priorité.
    final dynamic isResolvedRaw = challenge['is_resolved'];
    if (isResolvedRaw != null) {
      if (isResolvedRaw is bool) return isResolvedRaw;
      // Gérer les formes "1"/"0", "true"/"false", 1/0
      final String s = isResolvedRaw.toString().toLowerCase().trim();

      debugPrint ('is_resolved value: $s');
      if (s == 'true' || s == '1') return true;
      if (s == 'false' || s == '0') return false;
    }

    // 2) Fallback (compat rétro) si is_resolved est manquant ou illisible:
    final String expectedSolution = "${challenge['first_word']} ${challenge['second_word']} ${challenge['third_word']} ${challenge['fourth_word']} ${challenge['fifth_word']}"
        .toLowerCase()
        .trim();

    final proposalsData = challenge['proposals'];
    if (proposalsData == null) return false;

    try {
      if (proposalsData is String) {
        // Essayer JSON
        try {
          final List<dynamic> parsed = jsonDecode(proposalsData);
          for (var p in parsed) {
            if (p.toString().toLowerCase().trim() == expectedSolution) return true;
          }
          return false;
        } catch (_) {
          // Pas JSON: comparer la chaîne nettoyée
          final String cleaned = proposalsData
              .replaceAll(RegExp(r'^\[|\]$'), '')
              .replaceAll('"', '')
              .toLowerCase()
              .trim();
          return cleaned == expectedSolution;
        }
      } else if (proposalsData is List) {
        for (var p in proposalsData) {
          if (p.toString().toLowerCase().trim() == expectedSolution) return true;
        }
        return false;
      }
    } catch (_) {
      return false;
    }

    return false;
  }

  int _previousImagesCount(dynamic previousImages) {
    if (previousImages == null) return 0;

    try {
      if (previousImages is String) {
        // Peut être JSON (["url1","url2"]) ou CSV basique
        final dynamic parsed = jsonDecode(previousImages);
        if (parsed is List) return parsed.length;
        if (parsed is String) {
          // Un string dans un string, tenter un split
          return parsed.split(',').where((e) => e.trim().isNotEmpty).length;
        }
        return 0;
      } else if (previousImages is List) {
        return previousImages.length;
      }
    } catch (_) {
      // Si parsing JSON échoue, tenter un split simple
      return previousImages.toString().split(',').where((e) => e.trim().isNotEmpty).length;
    }
    return 0;
  }

  // Récupère une phrase aléatoire sur l'IA
  String get _randomAiPhrase {
    final random = Random();
    return _funnyAiPhrases[random.nextInt(_funnyAiPhrases.length)];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading ? _buildLoadingScreen() : _buildResultContent(),
    );
  }

  Widget _buildLoadingScreen() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
            Theme.of(context).colorScheme.secondary.withOpacity(0.05),
            Colors.white,
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Center(
                child: SizedBox(
                  width: 60,
                  height: 60,
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.primary,
                    strokeWidth: 6.0,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "Calcul des scores...",
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultContent() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _winningColor.withOpacity(0.2),
            _winningColor.withOpacity(0.05),
            Colors.white,
          ],
        ),
      ),
      child: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _buildScoreCard(),
                        const SizedBox(height: 16),
                        for (final c in _challenges) _buildChallengeCard(Map<String, dynamic>.from(c)),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16,vertical: 3),
                    child: ElevatedButton.icon(
                      icon: Icon(Icons.home),
                      label: Text('Menu principal'),
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: _winningColor.withOpacity(0.8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        elevation: 3,
                      ),
                      onPressed: () {
                        Navigator.of(context).pushNamedAndRemoveUntil('/main', (route) => false);
                      },
                    ),
                  )
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        children: [

          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      _winningColor.withOpacity(0.3),
                      _winningColor.withOpacity(0.1),
                    ],
                  ),
                ),
              ),
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: _winningColor.withOpacity(0.4),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.emoji_events_rounded,
                  size: 50,
                  color: _winningColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: [
                _winningColor,
                _winningColor.withOpacity(0.8),
              ],
            ).createShader(bounds),
            child: Text(
              'Victoire de l\'$_winningTeam !',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _winningColor.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  Icons.lightbulb_outline_rounded,
                  color: _winningColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _randomAiPhrase,
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: _winningColor.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.leaderboard_rounded,
                  size: 20,
                  color: Colors.grey,
                ),
                SizedBox(width: 8),
                Text(
                  "TABLEAU DES SCORES",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Row(
              children: [
                Expanded(
                  child: _buildTeamScoreColumn(
                    "Équipe bleue",
                    _team1Score,
                    Color(gd.team1ColorValue),
                    _winningTeam == "équipe bleur",
                  ),
                ),
                Container(
                  height: 80,
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  color: Colors.grey.withOpacity(0.3),
                ),
                Expanded(
                  child: _buildTeamScoreColumn(
                    "Équipe rouge",
                    _team2Score,
                    Color(gd.team2ColorValue),
                    _winningTeam == "équipe rouge",
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamScoreColumn(String teamName, int score, Color teamColor, bool isWinner) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isWinner)
              Icon(
                Icons.star_rounded,
                color: teamColor,
                size: 18,
              ),
            if (isWinner) const SizedBox(width: 4),
            Text(
              teamName,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isWinner ? FontWeight.bold : FontWeight.w500,
                color: teamColor,
              ),
            ),
            if (isWinner) const SizedBox(width: 4),
            if (isWinner)
              Icon(
                Icons.star_rounded,
                color: teamColor,
                size: 18,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          score.toString(),
          style: TextStyle(
            fontSize: 42,
            fontWeight: FontWeight.bold,
            color: teamColor.withOpacity(isWinner ? 1.0 : 0.7),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "points",
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildChallengeCard(Map<String, dynamic> challenge) {
    // Solution attendue

    final String solution =
        "${challenge['first_word']} ${challenge['second_word']} ${challenge['third_word']} ${challenge['fourth_word']} ${challenge['fifth_word']}";

    // Statut résolu
    final bool isSolved = _isChallengeSolved(challenge);

    // Équipes
    final int challengerId = int.tryParse(challenge['challenger_id'].toString()) ?? -1;
    final int challengedId = int.tryParse(challenge['challenged_id'].toString()) ?? -1;

    final bool challengerInTeam1 = gd.team1.contains(challengerId);
    final String challengerTeam = challengerInTeam1 ? "Équipe bleue" : "Équipe rouge";
    final Color challengerColor = challengerInTeam1 ? Color(gd.team1ColorValue) : Color(gd.team2ColorValue);

    final bool challengedInTeam1 = gd.team1.contains(challengedId);
    final String challengedTeam = challengedInTeam1 ? "Équipe bleue" : "Équipe rouge";
    final Color challengedColor = challengedInTeam1 ? Color(gd.team1ColorValue) : Color(gd.team2ColorValue);

    // Previous images
    final int prevImgCount = _previousImagesCount(challenge['previous_images']);
    final bool hasPenalty = prevImgCount > 1;
    final int penaltyTotal = 50 * (prevImgCount-1);
    final String? penaltyTeam = challenge['penalty_team'];
    final bool penaltyForTeam1 = penaltyTeam == 'team1';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: isSolved ? Colors.green.withOpacity(0.3) : Colors.grey.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // En-tête du challenge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isSolved ? Colors.green.withOpacity(0.1) : Colors.grey.withOpacity(0.05),
                border: Border(
                  bottom: BorderSide(
                    color: isSolved ? Colors.green.withOpacity(0.2) : Colors.transparent,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        isSolved ? Icons.check_circle_outline_rounded : Icons.panorama_rounded,
                        color: isSolved ? Colors.green : Colors.grey[600],
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Challenge #${challenge['id']}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isSolved ? Colors.green : Colors.grey[800],
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      if (isSolved)
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.green.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              const Text(
                                '+50',
                                style: TextStyle(
                                  color: Color(0xFF2E7D32),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(Icons.emoji_events_rounded, color: Colors.green[700], size: 12),
                            ],
                          ),
                        ),
                      if (hasPenalty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.red.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              Text(
                                '-50 x ${prevImgCount - 1} = -$penaltyTotal',
                                style: const TextStyle(
                                  color: Color(0xFFC62828),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.image_rounded, color: Colors.red[700], size: 12),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // Équipes impliquées
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildTeamTag("Proposé par", challengerTeam, challengerColor, Icons.draw_rounded),
                  Icon(Icons.arrow_forward_rounded, color: Colors.grey[400], size: 16),
                  _buildTeamTag("Pour", challengedTeam, challengedColor, Icons.person_outline_rounded),
                ],
              ),
            ),

            // Indication du malus (préciser sur quelle équipe)
            if (hasPenalty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.red[700], size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Malus -50: plusieurs images générées (${prevImgCount}). '
                            'Équipe pénalisée: ${penaltyForTeam1 ? 'Équipe Bleue' : 'Équipe Rouge'}',
                        style: TextStyle(
                          color: Colors.red[800],
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Image du challenge (image_path principal)
            Container(
              margin: const EdgeInsets.all(16),
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withOpacity(0.2)),
              ),
              child: challenge['image_path'] != null
                  ? ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: Colors.grey[100],
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.image_rounded, size: 40, color: Colors.grey[400]),
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24.0),
                              child: Text(
                                challenge['prompt'] ?? "Description non disponible",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Image.network(
                      challenge['image_path'],
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(),
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                (loadingProgress.expectedTotalBytes ?? 1)
                                : null,
                            color: Colors.grey[400],
                            strokeWidth: 2,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              )
                  : Center(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    challenge['prompt'] ?? "Description non disponible",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
            ),

            // Solution
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb_outline_rounded, color: Colors.amber[700], size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'À deviner :',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.amber[700],
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    solution,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800],
                    ),
                  ),
                ],
              ),
            ),

            // Propositions (si disponibles)
            if (challenge['proposals'] != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded, color: Colors.blue[700], size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Propositions :',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue[700],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _formatProposals(challenge['proposals']),
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: Colors.grey[800],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamTag(String label, String teamName, Color teamColor, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: teamColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: teamColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: teamColor, size: 14),
          const SizedBox(width: 4),
          Text(
            "$label $teamName",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: teamColor,
            ),
          ),
        ],
      ),
    );
  }

  String _formatProposals(dynamic proposals) {
    if (proposals == null) return "Aucune proposition";

    try {
      if (proposals is String) {
        final List<dynamic> parsedProposals = jsonDecode(proposals);
        return parsedProposals.join(", ");
      }
    } catch (_) {
      return proposals.toString();
    }

    if (proposals is List) {
      return proposals.join(", ");
    }

    return proposals.toString();
  }
}