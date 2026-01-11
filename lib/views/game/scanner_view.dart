import 'package:flutter/material.dart';
import 'package:qr_code_scanner_plus/qr_code_scanner_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/neon_button.dart';
import '../../core/widgets/glass_card.dart';
import '../../services/session_manager.dart';

/// Vue du scanner QR pour rejoindre une partie
class ScannerView extends StatefulWidget {
  const ScannerView({super.key});

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<ScannerView> {
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'QR');
  final TextEditingController _codeController = TextEditingController();

  QRViewController? _qrController;
  bool _isFlashOn = false;
  bool _showManualInput = false;
  bool _isProcessing = false;

  @override
  void dispose() {
    _qrController?.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _onQRViewCreated(QRViewController controller) {
    _qrController = controller;
    controller.scannedDataStream.listen((scanData) {
      if (!_isProcessing && scanData.code != null) {
        _processCode(scanData.code!);
      }
    });
  }

  Future<void> _processCode(String code) async {
    setState(() {
      _isProcessing = true;
    });

    _qrController?.pauseCamera();

    try {
      final gameId = int.tryParse(code);
      if (gameId != null) {
        final success = await SessionManager.joinGame(gameId);
        if (success && mounted) {
          Navigator.of(context).pushReplacementNamed('/lobby');
        } else {
          _showError('Impossible de rejoindre cette partie');
          _qrController?.resumeCamera();
        }
      } else {
        _showError('Code invalide');
        _qrController?.resumeCamera();
      }
    } catch (e) {
      _showError('Erreur: $e');
      _qrController?.resumeCamera();
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _toggleFlash() async {
    await _qrController?.toggleFlash();
    setState(() {
      _isFlashOn = !_isFlashOn;
    });
  }

  void _submitManualCode() {
    final code = _codeController.text.trim();
    if (code.isNotEmpty) {
      _processCode(code);
    }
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
        title: const Text('Rejoindre une partie'),
        actions: [
          IconButton(
            icon: Icon(
              _isFlashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              color: _isFlashOn ? AppColors.neonBlue : AppColors.textSecondary,
            ),
            onPressed: _toggleFlash,
          ),
        ],
      ),
      body: Stack(
        children: [
          // Scanner QR
          QRView(
            key: _qrKey,
            onQRViewCreated: _onQRViewCreated,
            overlay: QrScannerOverlayShape(
              borderColor: AppColors.neonPurple,
              borderRadius: AppRadius.lg,
              borderLength: 30,
              borderWidth: 4,
              cutOutSize: 250,
              overlayColor: AppColors.darkBackground.withOpacity(0.8),
            ),
          ),
          // Overlay UI
          SafeArea(
            child: Column(
              children: [
                const Spacer(),
                // Instructions
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: GlassCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      children: [
                        if (_isProcessing)
                          const CircularProgressIndicator(
                            color: AppColors.neonPurple,
                          )
                        else
                          const Icon(
                            Icons.qr_code_scanner_rounded,
                            color: AppColors.neonPurple,
                            size: 32,
                          ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          _isProcessing
                              ? 'Connexion en cours...'
                              : 'Scannez le QR code de la partie',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Bouton saisie manuelle
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _showManualInput = !_showManualInput;
                      });
                    },
                    icon: const Icon(Icons.keyboard_rounded),
                    label: const Text('Saisir le code manuellement'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.neonBlue,
                    ),
                  ),
                ),
                // Input manuel
                if (_showManualInput)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: GlassCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        children: [
                          TextField(
                            controller: _codeController,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 18,
                              letterSpacing: 2,
                            ),
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              hintText: 'Code de la partie',
                              hintStyle: TextStyle(color: AppColors.textMuted),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          NeonButton(
                            label: 'Rejoindre',
                            icon: Icons.login_rounded,
                            isLoading: _isProcessing,
                            onPressed: _submitManualCode,
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
