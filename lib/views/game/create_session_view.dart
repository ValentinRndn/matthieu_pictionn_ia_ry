import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:convert';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/neon_button.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue de creation d'une nouvelle session de jeu
class CreateSessionView extends StatefulWidget {
  const CreateSessionView({super.key});

  @override
  State<CreateSessionView> createState() => _CreateSessionViewState();
}

class _CreateSessionViewState extends State<CreateSessionView> {
  bool _isLoading = true;
  String? _errorMessage;
  String _gameCode = '';
  bool _gameCreated = false;
  final GlobalKey _qrKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _createSession();
  }

  Future<void> _createSession() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse('${SessionManager.apiBaseUrl}/game_sessions'),
        headers: SessionManager.authHeaders,
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['id'] != null) {
          SessionManager.gameId = data['id'];
          setState(() {
            _gameCode = data['id'].toString();
            _gameCreated = true;
            _isLoading = false;
          });
        } else {
          setState(() {
            _errorMessage = 'Code de partie non recu';
            _isLoading = false;
          });
        }
      } else {
        final data = jsonDecode(response.body);
        setState(() {
          _errorMessage = data['message'] ?? 'Erreur de creation';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Erreur reseau: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _shareQrCode() async {
    try {
      final boundary = _qrKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final file = await File('${tempDir.path}/qr_code.png').create();
      await file.writeAsBytes(pngBytes);

      final params = ShareParams(
        text: 'Rejoins ma partie Pictionary AI !\n'
            'Code: $_gameCode',
        files: [XFile(file.path)],
      );

      await SharePlus.instance.share(params);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur de partage: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _startGame() {
    SessionManager.initNewGame(SessionManager.gameId, SessionManager.playerName);
    _joinGame();
    Navigator.of(context).pushNamed('/lobby');
  }

  Future<void> _joinGame() async {
    await SessionManager.joinGame(SessionManager.gameId, color: 'magenta');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (_gameCreated)
            IconButton(
              icon: const Icon(Icons.share_rounded),
              onPressed: _shareQrCode,
            ),
        ],
      ),
      body: DarkGradientContainer(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: _isLoading
                ? _buildLoadingState()
                : _errorMessage != null
                    ? _buildErrorState()
                    : _buildSuccessState(),
          ),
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
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.darkCard,
              boxShadow: [
                BoxShadow(
                  color: AppColors.neonPurple.withOpacity(0.3),
                  blurRadius: 20,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: const Center(
              child: CircularProgressIndicator(
                color: AppColors.neonPurple,
                strokeWidth: 3,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Creation de la partie...',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: GlassCard(
        padding: const EdgeInsets.all(AppSpacing.xl),
        borderColor: AppColors.error.withOpacity(0.5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 64,
              color: AppColors.error,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              _errorMessage!,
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
              onPressed: _createSession,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessState() {
    return Column(
      children: [
        const SizedBox(height: AppSpacing.lg),
        const Text(
          'Nouvelle partie',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Partagez ce code pour inviter des joueurs',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
          ),
        ),
        const Spacer(),
        // QR Code
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          hasGlow: true,
          child: Column(
            children: [
              RepaintBoundary(
                key: _qrKey,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: QrImageView(
                    data: _gameCode,
                    version: QrVersions.auto,
                    size: 180,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              // Code de la partie
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: AppColors.neonPurple.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: AppColors.neonPurple.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.tag_rounded,
                      color: AppColors.neonPurple,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Code: $_gameCode',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        // Actions
        NeonButton(
          label: 'Demarrer la partie',
          icon: Icons.play_arrow_rounded,
          onPressed: _startGame,
        ),
        const SizedBox(height: AppSpacing.md),
        NeonButton(
          label: 'Nouvelle partie',
          icon: Icons.refresh_rounded,
          isPrimary: false,
          onPressed: _createSession,
        ),
      ],
    );
  }
}
