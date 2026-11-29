import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:clipboard/clipboard.dart';
import 'overlay.dart'; // Импортируем наш оверлей

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CheatApp());
}

class CheatApp extends StatelessWidget {
  const CheatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData.dark(),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    if (!await FlutterOverlayWindow.isPermissionGranted()) {
      await FlutterOverlayWindow.requestPermission();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("ROCKET Chess Cheat")),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              onPressed: () async {
                String? fen = await FlutterClipboard.paste();
                if (fen == null || fen.isEmpty || !fen.contains('/')) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Скопируй FEN в шахматном приложении!")),
                  );
                  return;
                }

                if (!await FlutterOverlayWindow.isActive()) {
                  await FlutterOverlayWindow.showOverlay(
                    enableDrag: true,
                    overlayFlags: OverlayFlag.defaultFlags,
                  );
                }

                await FlutterOverlayWindow.shareData(fen);
              },
              child: const Text("Показать стрелку (вставь FEN)"),
            ),
            const SizedBox(height: 20),
            const Text("1. Скопируй FEN в игре\n2. Нажми кнопку\n3. Смотри на стрелку"),
          ],
        ),
      ),
    );
  }
}
