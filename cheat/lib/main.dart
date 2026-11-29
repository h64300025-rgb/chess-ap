import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'overlay.dart';

// Обязательная точка входа для оверлея, чтобы Flutter знал, откуда запускать overlayMain
@pragma("vm:entry-point")
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: OverlayScreen(),
  ));
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CheatApp());
}

class CheatApp extends StatelessWidget {
  const CheatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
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

  Future<void> _showOverlayWithFen() async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    final String? fen = clipboardData?.text?.trim();

    if (fen == null || fen.isEmpty || !fen.contains('/')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Сначала скопируйте правильный FEN позиции!'),
        ),
      );
      return;
    }

    if (!await FlutterOverlayWindow.isActive()) {
      await FlutterOverlayWindow.showOverlay(
        enableDrag: false,
        flag: OverlayFlag.clickThrough,
        width: WindowSize.matchParent,
        height: WindowSize.matchParent,
      );
      // Небольшая задержка, чтобы оверлей успел инициализировать слушатель
      await Future.delayed(const Duration(milliseconds: 500));
    }

    await FlutterOverlayWindow.shareData(fen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ROCKET CHESS CHEAT')),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              onPressed: _showOverlayWithFen,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
              ),
              child: const Text('Показать подсказку из буфера'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () async {
                await FlutterOverlayWindow.closeOverlay();
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 45),
              ),
              child: const Text('Закрыть оверлей'),
            ),
            const SizedBox(height: 24),
            const Text(
              '1. Скопируй FEN текущей партии в буфер обмена.\n'
              '2. Нажми «Показать подсказку».\n'
              '3. Оверлей нарисует лучший ход поверх экрана.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
