import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:stockfish_flutter_plus/stockfish_flutter_plus.dart';

@pragma("vm:entry-point")
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: OverlayScreen(),
  ));
}

class OverlayScreen extends StatefulWidget {
  const OverlayScreen({super.key});

  @override
  State<OverlayScreen> createState() => _OverlayScreenState();
}

class _OverlayScreenState extends State<OverlayScreen> {
  final Stockfish _stockfish = Stockfish();
  String? bestMove;

  @override
  void initState() {
    super.initState();
    _initStockfish();

    FlutterOverlayWindow.overlayListener.listen((event) async {
      if (event is String && event.contains('/')) {
        _analyzeFen(event);
      }
    });
  }

  Future<void> _initStockfish() async {
    await _stockfish.start();
  }

  Future<void> _analyzeFen(String fen) async {
    _stockfish.sendCommand('position fen $fen');
    _stockfish.sendCommand('go depth 15');

    _stockfish.stream.listen((line) {
      if (line.startsWith('bestmove')) {
        String move = line.split(' ')[1];
        setState(() {
          bestMove = move;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (bestMove == null) return const SizedBox.shrink();

    final size = MediaQuery.of(context).size;

    return IgnorePointer(
      child: CustomPaint(
        size: Size(size.width, size.height),
        painter: ArrowPainter(move: bestMove!),
      ),
    );
  }
}

class ArrowPainter extends CustomPainter {
  final String move;
  ArrowPainter({required this.move});

  @override
  void paint(Canvas canvas, Size size) {
    // ВНИМАНИЕ: Координаты (boardTop, boardLeft, boardWidth) нужно будет подогнать
    final double boardTop = size.height * 0.3;
    final double boardLeft = size.width * 0.1;
    final double boardWidth = size.width * 0.8;
    final double cellSize = boardWidth / 8;

    Offset getSquareCenter(String square) {
      int file = square.codeUnitAt(0) - 'a'.codeUnitAt(0);
      int rank = 8 - int.parse(square[1]);
      return Offset(
        boardLeft + (file + 0.5) * cellSize,
        boardTop + (rank + 0.5) * cellSize,
      );
    }

    final from = getSquareCenter(move.substring(0, 2));
    final to = getSquareCenter(move.substring(2, 4));

    final paint = Paint()
      ..color = Colors.greenAccent.withOpacity(0.7)
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(from, to, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
