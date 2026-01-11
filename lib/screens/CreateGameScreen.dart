import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'dart:typed_data'; // For ByteData

import '../data/global_data.dart' as gd;

class CreateGameScreen extends StatefulWidget {
  const CreateGameScreen({Key? key}) : super(key: key);

  @override
  State<CreateGameScreen> createState() => _CreateGameScreenState();
}

class _CreateGameScreenState extends State<CreateGameScreen> {
  bool _isLoading = true;
  String _errorMessage = '';
  String _gameCode = '';
  bool _gameCreated = false;
  final GlobalKey _qrKey = GlobalKey(); // Key for capturing the QR code image

  @override
  void initState() {
    super.initState();
    createGameSession();
  }

  void _logDebug(String title, dynamic content) {
    print('===== DEBUG: $title =====');
    print(content);
    print('========================');
  }

  Future<void> createGameSession() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    final String endpoint = '${gd.apiBaseUrl}/game_sessions';

    try {
      final response = await http.post(
        Uri.parse(endpoint),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer ${gd.appToken}',
        },
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['id'] != null) {
          gd.gameId = data['id'];
          _logDebug('GAME SESSION CREATED', 'ID: ${gd.gameId}');
        }

        if (data['player_id'] != null) {
          gd.playerId = data['player_id'];
          _logDebug('PLAYER ID SET', 'Player ID: ${gd.playerId}');
        }

        if (data['id'] != null) {
          setState(() {
            _gameCode = data['id'].toString();
            _gameCreated = true;
            _isLoading = false;
          });
          _logDebug('GAME CODE RECEIVED', 'Code: $_gameCode');
        } else {
          setState(() {
            _errorMessage = 'Le code de partie n\'a pas été retourné par le serveur';
            _isLoading = false;
          });
        }
      } else {
        Map<String, dynamic> data = {};
        try {
          data = jsonDecode(response.body);
          setState(() {
            _errorMessage = data['message'] ?? 'Erreur lors de la création de la partie';
            _isLoading = false;
          });
        } catch (e) {
          _logDebug('JSON DECODE ERROR', e.toString());
          setState(() {
            _errorMessage = 'Erreur lors de la création de la partie (${response.statusCode})';
            _isLoading = false;
          });
        }

        _logDebug('CREATE GAME ERROR', _errorMessage);
      }
    } catch (e) {
      _logDebug('CREATE GAME EXCEPTION', e.toString());

      setState(() {
        _isLoading = false;
        _errorMessage = 'Erreur de connexion: ${e.toString()}';
      });
    }
  }

  Future<void> _shareQrCode() async {
    try {
      // Capture the QR code as an image
      RenderRepaintBoundary boundary =
      _qrKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      // Save the image to a temporary file
      final tempDir = await getTemporaryDirectory();
      final file = await File('${tempDir.path}/qr_code.png').create();
      await file.writeAsBytes(pngBytes);

      // Share the image with a festive message

      final params = ShareParams(
        text: '🎉 Rejoins ma partie sur PICTION IA RY ! 🎨\n'
            'Scanne le QR Code ou utilise ce code pour te connecter : $_gameCode\n'
            'Prêt(e) à dessiner et deviner ? 😄',
        files: [XFile(file.path)], // Convert the file path to an XFile object
      );

      final result = await SharePlus.instance.share(params);

      if (result.status == ShareResultStatus.success) {
        print('Thank you for sharing the picture!');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur lors du partage du QR Code : $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nouvelle partie'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _gameCreated ? _shareQrCode : null, // Share only when game is created
          ),
        ],
      ),
      body: Center(
        child: _isLoading
            ? Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Création de la partie en cours...')
          ],
        )
            : _errorMessage.isNotEmpty
            ? Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
              size: 60,
            ),
            SizedBox(height: 16),
            Text(
              _errorMessage,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 32),
            ElevatedButton(
              onPressed: createGameSession,
              child: Text('Réessayer'),
            ),
          ],
        )
            : Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Partagez ce QR code avec les joueurs',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 30),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 2,
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
                color: Colors.white,
              ),
              padding: const EdgeInsets.all(16),
              child: RepaintBoundary(
                key: _qrKey, // Capture QR code with this key
                child: QrImageView(
                  data: _gameCode,
                  version: QrVersions.auto,
                  size: 200.0,
                  backgroundColor: Colors.white,
                  errorStateBuilder: (cxt, err) {
                    return Center(
                      child: Text(
                        'Erreur de génération du QR code',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Code de la partie: $_gameCode',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Theme.of(context).colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: () {
                        gd.initNewGame(gd.gameId, gd.pseudo);
                        joinGame(gd.gameId, gd.pseudo);
                        Navigator.of(context).pushNamed('/waitingRoom');
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Démarrer la partie'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: createGameSession,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Créer une nouvelle partie'),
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
}

void joinGame(int gameId, String pseudo) {
  http.post(
    Uri.parse('${gd.apiBaseUrl}/game_sessions/$gameId/join'),
    headers: <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
      'Authorization': 'Bearer ${gd.appToken}',
    },
    body: jsonEncode(<String, dynamic>{'color': 'red'}),
  ).then((response) {
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['player_id'] != null) {
        gd.playerId = data['player_id'];
        print('PLAYER ID SET: ${gd.playerId}');
      }
    } else {
      print('Failed to join game: ${response.statusCode}');
    }
  }).catchError((error) {
    print('Error joining game: $error');
  });
}