import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_theme.dart';
import '../../core/widgets/neon_button.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue de creation des challenges
class ChallengeBuilderView extends StatefulWidget {
  const ChallengeBuilderView({super.key});

  @override
  State<ChallengeBuilderView> createState() => _ChallengeBuilderViewState();
}

class _ChallengeBuilderViewState extends State<ChallengeBuilderView> {
  static const int numberOfChallenges = 3;
  bool _isSubmitting = false;

  late List<TextEditingController> _word1Controllers;
  late List<TextEditingController> _word2Controllers;
  late List<List<TextEditingController>> _forbiddenControllers;
  late List<String> _article1Selections;
  late List<String> _prepositionSelections;
  late List<String> _article2Selections;

  @override
  void initState() {
    super.initState();
    _word1Controllers = List.generate(numberOfChallenges, (_) => TextEditingController());
    _word2Controllers = List.generate(numberOfChallenges, (_) => TextEditingController());
    _forbiddenControllers = List.generate(
      numberOfChallenges,
      (_) => List.generate(3, (_) => TextEditingController()),
    );
    _article1Selections = List.generate(numberOfChallenges, (_) => 'un');
    _prepositionSelections = List.generate(numberOfChallenges, (_) => 'sur');
    _article2Selections = List.generate(numberOfChallenges, (_) => 'un');
  }

  @override
  void dispose() {
    for (var c in _word1Controllers) {
      c.dispose();
    }
    for (var c in _word2Controllers) {
      c.dispose();
    }
    for (var list in _forbiddenControllers) {
      for (var c in list) {
        c.dispose();
      }
    }
    super.dispose();
  }

  String _getRandomSuggestion(List<String> suggestions) {
    if (suggestions.isEmpty) return '';
    return suggestions[Random().nextInt(suggestions.length)];
  }

  List<String> _getRandomForbiddenWords(String word) {
    final suggestions = SessionManager.forbiddenWordSuggestions[word] ?? [];
    if (suggestions.isNotEmpty) {
      final shuffled = List<String>.from(suggestions)..shuffle();
      return shuffled.take(3).toList();
    }
    return ['Interdit 1', 'Interdit 2', 'Interdit 3'];
  }

  void _fillWithSuggestions() {
    for (int i = 0; i < numberOfChallenges; i++) {
      final word1 = _getRandomSuggestion(SessionManager.input1Suggestions);
      final word2 = _getRandomSuggestion(SessionManager.input2Suggestions);

      _word1Controllers[i].text = word1;
      _word2Controllers[i].text = word2;

      _article1Selections[i] = Random().nextBool() ? 'un' : 'une';
      _prepositionSelections[i] = Random().nextBool() ? 'sur' : 'dans';
      _article2Selections[i] = Random().nextBool() ? 'un' : 'une';

      final forbidden1 = _getRandomForbiddenWords(word1);
      final forbidden2 = _getRandomForbiddenWords(word2);
      final allForbidden = [...forbidden1, ...forbidden2]..shuffle();

      final uniqueWords = <String>{};
      int wordIndex = 0;

      for (int j = 0; j < 3; j++) {
        while (wordIndex < allForbidden.length && uniqueWords.contains(allForbidden[wordIndex])) {
          wordIndex++;
        }
        if (wordIndex < allForbidden.length) {
          _forbiddenControllers[i][j].text = allForbidden[wordIndex];
          uniqueWords.add(allForbidden[wordIndex]);
          wordIndex++;
        } else {
          _forbiddenControllers[i][j].text = 'Interdit ${j + 1}';
        }
      }
    }
    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Suggestions ajoutees !'),
        backgroundColor: AppColors.neonPurple,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
    );
  }

  bool _isValidChallenge(int index) {
    return _word1Controllers[index].text.isNotEmpty &&
        _word2Controllers[index].text.isNotEmpty &&
        _forbiddenControllers[index].every((c) => c.text.isNotEmpty);
  }

  bool _areAllChallengesValid() {
    for (int i = 0; i < numberOfChallenges; i++) {
      if (!_isValidChallenge(i)) return false;
    }
    return true;
  }

  Future<bool> _sendChallenge(Map<String, dynamic> challenge) async {
    try {
      final response = await http.post(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions/${SessionManager.gameId}/challenges'),
        headers: SessionManager.authHeaders,
        body: jsonEncode(challenge),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('[ChallengeBuilder] Error sending challenge: $e');
      return false;
    }
  }

  Future<void> _submitChallenges() async {
    if (!_areAllChallengesValid() || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      bool allSuccess = true;

      for (int i = 0; i < numberOfChallenges; i++) {
        final challenge = {
          'first_word': _article1Selections[i],
          'second_word': _word1Controllers[i].text,
          'third_word': _prepositionSelections[i],
          'fourth_word': _article2Selections[i],
          'fifth_word': _word2Controllers[i].text,
          'forbidden_words': _forbiddenControllers[i].map((c) => c.text).toList(),
        };

        final success = await _sendChallenge(challenge);
        if (!success) allSuccess = false;
      }

      if (allSuccess && mounted) {
        Navigator.of(context).pushReplacementNamed('/sync');
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Erreur lors de l\'envoi des challenges'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Creez vos challenges'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => _showLeaveDialog(),
        ),
      ),
      body: DarkGradientContainer(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    _buildInstructionCard(),
                    const SizedBox(height: AppSpacing.lg),
                    for (int i = 0; i < numberOfChallenges; i++) ...[
                      _buildChallengeCard(i),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ],
                ),
              ),
              _buildSubmitBar(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showLeaveDialog() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        title: const Text('Quitter ?', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'Vos challenges en cours seront perdus.',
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

  Widget _buildInstructionCard() {
    return GlassCard(
      borderColor: AppColors.neonPurple.withOpacity(0.5),
      hasGlow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.neonPurple.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(Icons.lightbulb_rounded, color: AppColors.neonPurple, size: 24),
              ),
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Text(
                  'Comment ca marche ?',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Chaque challenge doit etre de la forme :\n"Un/Une [mot 1] Sur/Dans Un/Une [mot 2]"\n\nAjoutez 3 mots interdits pour chaque challenge.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: _fillWithSuggestions,
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('Besoin d\'inspiration ?'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.neonBlue,
              side: BorderSide(color: AppColors.neonBlue.withOpacity(0.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChallengeCard(int index) {
    return GlassCard(
      borderColor: AppColors.neonPink.withOpacity(0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                'Challenge ${index + 1}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Premiere ligne : article + mot 1
          Row(
            children: [
              _buildDropdown(
                value: _article1Selections[index],
                items: ['un', 'une'],
                onChanged: (v) => setState(() => _article1Selections[index] = v!),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _buildTextField(_word1Controllers[index], 'ex: Ninja')),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Deuxieme ligne : preposition + article + mot 2
          Row(
            children: [
              _buildDropdown(
                value: _prepositionSelections[index],
                items: ['sur', 'dans'],
                onChanged: (v) => setState(() => _prepositionSelections[index] = v!),
              ),
              const SizedBox(width: AppSpacing.sm),
              _buildDropdown(
                value: _article2Selections[index],
                items: ['un', 'une'],
                onChanged: (v) => setState(() => _article2Selections[index] = v!),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _buildTextField(_word2Controllers[index], 'ex: Montagne')),
            ],
          ),

          // Apercu
          Container(
            margin: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.neonPurple.withOpacity(0.1),
                  AppColors.neonPink.withOpacity(0.1),
                ],
              ),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.neonPurple.withOpacity(0.3)),
            ),
            child: Text(
              '${_article1Selections[index].capitalize()} ${_word1Controllers[index].text} ${_prepositionSelections[index]} ${_article2Selections[index]} ${_word2Controllers[index].text}',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.neonPurple,
              ),
            ),
          ),

          // Mots interdits
          const Divider(color: AppColors.darkCard, height: AppSpacing.lg),
          Row(
            children: [
              Icon(Icons.block_rounded, color: AppColors.error.withOpacity(0.8), size: 18),
              const SizedBox(width: AppSpacing.sm),
              const Text(
                'Mots interdits',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (int j = 0; j < 3; j++) ...[
            _buildTextField(
              _forbiddenControllers[index][j],
              'Mot interdit ${j + 1}',
              prefixIcon: Icons.block_rounded,
            ),
            if (j < 2) const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.neonPurple.withOpacity(0.3)),
      ),
      child: DropdownButton<String>(
        value: value,
        items: items.map((item) => DropdownMenuItem(
          value: item,
          child: Text(item, style: const TextStyle(color: AppColors.textPrimary)),
        )).toList(),
        onChanged: onChanged,
        dropdownColor: AppColors.darkSurface,
        underline: const SizedBox(),
        icon: const Icon(Icons.expand_more_rounded, color: AppColors.neonPurple, size: 20),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, {IconData? prefixIcon}) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: AppColors.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.textMuted),
        filled: true,
        fillColor: AppColors.darkCard,
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, color: AppColors.error.withOpacity(0.6), size: 18)
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide(color: AppColors.neonPurple.withOpacity(0.5)),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      ),
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _buildSubmitBar() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        border: Border(top: BorderSide(color: AppColors.darkCard)),
      ),
      child: SafeArea(
        top: false,
        child: NeonButton(
          label: 'Envoyer mes challenges',
          icon: Icons.send_rounded,
          isLoading: _isSubmitting,
          onPressed: _areAllChallengesValid() ? _submitChallenges : null,
        ),
      ),
    );
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}
