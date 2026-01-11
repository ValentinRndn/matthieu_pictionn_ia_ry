import 'dart:developer';
import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:qr_code_scanner_plus/qr_code_scanner_plus.dart';
import 'package:http/http.dart' as http;

import '../data/global_data.dart' as gd;

class Qrscreen extends StatefulWidget {
  const Qrscreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _QRViewExampleState();
}

class _QRViewExampleState extends State<Qrscreen> {
  Barcode? result;
  QRViewController? controller;
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  bool permissionGranted = false;
  bool _isProcessing = false;
  String _errorMessage = '';
  String _successMessage = '';
  String _selectedColor = '';

  // Contrôleur pour le champ de texte du code de partie
  final TextEditingController _codeController = TextEditingController();

  // État pour afficher/masquer le formulaire manuel
  bool _showManualEntry = false;

  @override
  void initState() {
    super.initState();
    // Assigner une couleur aléatoire au démarrage
    _assignRandomColor();
  }

  // Assigne aléatoirement une couleur (bleu ou rouge)
  void _assignRandomColor() {
    final random = Random();
    _selectedColor = random.nextBool() ? 'blue' : 'red';
    _logDebug('RANDOM COLOR ASSIGNED', _selectedColor);
  }

  @override
  void reassemble() {
    super.reassemble();
    try {
      if (Platform.isAndroid) {
        controller?.pauseCamera();
      }
      if (controller != null) {
        controller!.resumeCamera();
      }
    } catch (e) {
      debugPrint('Erreur lors de la réinitialisation de la caméra: $e');
    }
  }

  @override
  void dispose() {
    try {
      controller?.dispose();
    } catch (e) {
      debugPrint('Erreur lors de la disposition du contrôleur: $e');
    }
    _codeController.dispose();
    super.dispose();
  }

  // Log pour le débogage
  void _logDebug(String title, dynamic content) {
    debugPrint('===== DEBUG: $title =====');
    debugPrint(content.toString());
    debugPrint('========================');
  }

  // Joindre une partie avec le code scanné ou saisi manuellement
  Future<bool> joinGameSession(String gameSessionCode) async {
    if (_isProcessing) return false;

    setState(() {
      _isProcessing = true;
      _errorMessage = '';
      _successMessage = '';
    });

    try {
      // Pause de la caméra pendant le traitement si elle est active
      if (!_showManualEntry) {
        controller?.pauseCamera();
      }

      final String gameSessionId = gameSessionCode.trim();

      if (gameSessionId.isEmpty) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Code invalide ou vide';
        });
        if (!_showManualEntry) {
          controller?.resumeCamera();
        }
        return false;
      }

      // Préparer les données pour la requête avec la couleur aléatoire
      final Map<String, dynamic> requestBody = {
        'player_id': gd.playerId,
        'color': _selectedColor  // Ajout de la couleur aléatoire
      };

      final String endpoint = '${gd.apiBaseUrl}/game_sessions/$gameSessionId/join';

      _logDebug('JOIN GAME REQUEST', 'URL: $endpoint');
      _logDebug('REQUEST HEADERS', {
        'Content-Type': 'application/json; charset=UTF-8',
        'Authorization': 'Bearer ${gd.appToken}'
      });
      _logDebug('REQUEST BODY', requestBody);

      final response = await http.post(
        Uri.parse(endpoint),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer ${gd.appToken}',
        },
        body: jsonEncode(requestBody),
      );

      _logDebug('JOIN GAME RESPONSE', 'Status Code: ${response.statusCode}');
      _logDebug('RESPONSE BODY', response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Succès: joueur ajouté à la partie
        final data = jsonDecode(response.body);

        // Stocker les informations de la partie
        gd.gameId = int.parse(gameSessionId);

        // Stocker également la couleur assignée
        gd.playerColor = _selectedColor;

        // Si la réponse contient d'autres informations utiles, les stocker
        if (data['game_session'] != null) {
          // Stocker toutes les infos utiles de la session
          _logDebug('GAME SESSION DATA', data['game_session']);
        }

        setState(() {
          _isProcessing = false;
          _successMessage = 'Vous avez rejoint la partie avec succès!\nÉquipe: ${_selectedColor == 'blue' ? 'Bleue' : 'Rouge'}';
        });

        // Attendre un court instant pour montrer le message de succès
        await Future.delayed(const Duration(seconds: 1));

        // Naviguer vers la salle d'attente
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/waitingRoom');
        }

        return true;
      } else {
        // Erreur lors de la tentative de rejoindre la partie
        Map<String, dynamic> data = {};
        try {
          data = jsonDecode(response.body);
          setState(() {
            _isProcessing = false;
            _errorMessage = data['error'] ?? 'Erreur en rejoignant la partie';
          });
        } catch (e) {
          setState(() {
            _isProcessing = false;
            _errorMessage = 'Erreur (${response.statusCode}): Impossible de rejoindre la partie';
          });
        }

        // Réactiver la caméra après quelques secondes si on est en mode scanner
        if (!_showManualEntry) {
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) {
              controller?.resumeCamera();
            }
          });
        }

        return false;
      }
    } catch (e) {
      _logDebug('JOIN GAME EXCEPTION', e.toString());

      setState(() {
        _isProcessing = false;
        _errorMessage = 'Erreur: ${e.toString()}';
      });

      // Réactiver la caméra après quelques secondes si on est en mode scanner
      if (!_showManualEntry) {
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            controller?.resumeCamera();
          }
        });
      }

      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_showManualEntry ? 'Entrer un code' : 'Scanner QR Code'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        // Ajout d'un indicateur de couleur dans l'AppBar
        actions: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _selectedColor == 'blue' ? Colors.blue : Colors.red,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                _selectedColor == 'blue' ? 'Équipe Bleue' : 'Équipe Rouge',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: _showManualEntry
                  ? _buildManualEntryView(context)
                  : _buildScannerView(context),
            ),
            Container(
              padding: const EdgeInsets.all(16.0),
              width: double.infinity,
              color: Theme.of(context).colorScheme.surface,
              child: Column(
                children: [
                  // Affichage de la couleur assignée
                  Container(
                    margin: EdgeInsets.only(bottom: 12),
                    padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    decoration: BoxDecoration(
                      color: _selectedColor == 'blue' ? Colors.blue.withOpacity(0.2) : Colors.red.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _selectedColor == 'blue' ? Colors.blue : Colors.red,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.people,
                          color: _selectedColor == 'blue' ? Colors.blue : Colors.red,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Vous rejoindrez l\'équipe ${_selectedColor == 'blue' ? 'Bleue' : 'Rouge'}',
                          style: TextStyle(
                            color: _selectedColor == 'blue' ? Colors.blue : Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Information sur le mode actuel
                  Text(
                    _showManualEntry
                        ? 'Entrez le code de la partie'
                        : (result != null
                        ? 'Code scanné: ${result!.code}'
                        : 'Scannez le QR code de la partie'),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  if (!permissionGranted && !_showManualEntry)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        'Autorisation caméra requise',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),

                  // Bouton pour basculer entre les modes
                  OutlinedButton.icon(
                    icon: Icon(_showManualEntry ? Icons.qr_code_scanner : Icons.keyboard),
                    label: Text(_showManualEntry ? 'Scanner un QR code' : 'Entrer un code manuellement'),
                    onPressed: () {
                      setState(() {
                        _showManualEntry = !_showManualEntry;
                        _errorMessage = '';

                        // Si on revient au scanner, on réinitialise le contrôleur texte
                        if (!_showManualEntry) {
                          _codeController.clear();
                          // Et on réactive la caméra
                          Future.delayed(Duration(milliseconds: 300), () {
                            if (mounted) controller?.resumeCamera();
                          });
                        } else {
                          // Si on passe au mode manuel, on pause la caméra
                          controller?.pauseCamera();
                        }
                      });
                    },
                  ),

                  const SizedBox(height: 8),

                  // Boutons pour changer d'équipe et rejoindre la partie
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: Icon(Icons.refresh),
                          label: Text('Changer d\'équipe'),
                          style: ElevatedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: _selectedColor == 'blue' ? Colors.red : Colors.blue,
                          ),
                          onPressed: () {
                            setState(() {
                              _selectedColor = _selectedColor == 'blue' ? 'red' : 'blue';
                            });
                          },
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: (_showManualEntry && _codeController.text.isNotEmpty) ||
                              (!_showManualEntry && result != null && !_isProcessing)
                              ? () => _showManualEntry
                              ? joinGameSession(_codeController.text)
                              : joinGameSession(result!.code ?? '')
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                          ),
                          child: const Text('Rejoindre la partie'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Vue pour l'entrée manuelle du code
  Widget _buildManualEntryView(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Ferme le clavier quand on clique à l'extérieur
        FocusScope.of(context).unfocus();
      },
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight, // Prend toute la hauteur disponible
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView( // Ajout pour éviter les débordements liés au clavier
                  child: IntrinsicHeight(
                    child: Column(
                      mainAxisSize: MainAxisSize.min, // Adapte la taille au contenu
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          Icons.input,
                          size: 64,
                          color: Theme.of(context).colorScheme.primary.withOpacity(0.7),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Entrez le code de la partie',
                          style: Theme.of(context).textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _codeController,
                          decoration: InputDecoration(
                            labelText: 'Code de partie',
                            hintText: 'Ex: 12345',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.numbers),
                            suffixIcon: _codeController.text.isNotEmpty
                                ? IconButton(
                              icon: Icon(Icons.clear),
                              onPressed: () {
                                setState(() {
                                  _codeController.clear();
                                });
                              },
                            )
                                : null,
                          ),
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.go,
                          onChanged: (value) {
                            setState(() {
                              gd.gameId = int.tryParse(value) ?? 0;
                            });
                          },
                          onSubmitted: (value) {
                            if (value.isNotEmpty) {
                              joinGameSession(value);
                            }
                          },
                        ),
                        const SizedBox(height: 16),

                        // Affichage des messages d'erreur
                        if (_errorMessage.isNotEmpty)
                          Container(
                            padding: EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline, color: Colors.red),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage,
                                    style: TextStyle(color: Colors.red.shade700),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Affichage des messages de succès
                        if (_successMessage.isNotEmpty)
                          Container(
                            padding: EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.check_circle_outline, color: Colors.green),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _successMessage,
                                    style: TextStyle(color: Colors.green.shade700),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Affichage du chargement
                        if (_isProcessing)
                          Padding(
                            padding: const EdgeInsets.only(top: 16.0),
                            child: Column(
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 8),
                                Text('Connexion en cours...'),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Vue pour le scanner QR
  Widget _buildScannerView(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        _buildQrView(context),

        // Afficher une animation de chargement pendant le traitement
        if (_isProcessing)
          Container(
            color: Colors.black54,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  'Connexion en cours...',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),

        // Afficher le message d'erreur s'il y en a un
        if (_errorMessage.isNotEmpty)
          Container(
            color: Colors.black54,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  color: Colors.red,
                  size: 48,
                ),
                const SizedBox(height: 16),
                Text(
                  _errorMessage,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

        // Afficher le message de succès s'il y en a un
        if (_successMessage.isNotEmpty)
          Container(
            color: Colors.black54,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: Colors.green,
                  size: 48,
                ),
                const SizedBox(height: 16),
                Text(
                  _successMessage,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildQrView(BuildContext context) {
    try {
      var scanArea = (MediaQuery.of(context).size.width < 400 ||
          MediaQuery.of(context).size.height < 400)
          ? 150.0
          : 300.0;

      return QRView(
        key: qrKey,
        onQRViewCreated: _onQRViewCreated,
        overlay: QrScannerOverlayShape(
            borderColor: Theme.of(context).colorScheme.primary,
            borderRadius: 10,
            borderLength: 30,
            borderWidth: 10,
            cutOutSize: scanArea),
        onPermissionSet: (ctrl, p) => _onPermissionSet(context, ctrl, p),
      );
    } catch (e) {
      debugPrint('Erreur lors de la création de QRView: $e');
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Impossible d\'initialiser la caméra',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Retour'),
            ),
          ],
        ),
      );
    }
  }

  void _onQRViewCreated(QRViewController controller) {
    try {
      setState(() {
        this.controller = controller;
      });
      controller.scannedDataStream.listen((scanData) {
        if (!_isProcessing && !_showManualEntry && scanData.code != null && scanData.code!.isNotEmpty) {
          setState(() {
            result = scanData;
          });

          // Traiter automatiquement le code QR
          joinGameSession(scanData.code ?? '');
        }
      });
    } catch (e) {
      debugPrint('Erreur lors de la création du contrôleur QR: $e');
    }
  }

  void _onPermissionSet(BuildContext context, QRViewController ctrl, bool p) {
    debugPrint('${DateTime.now().toIso8601String()}_onPermissionSet $p');
    setState(() {
      permissionGranted = p;
    });
    if (!p) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Permission refusée pour la caméra')),
      );
    }
  }
}