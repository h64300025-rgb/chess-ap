import 'dart:math' as math;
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
  bool isBlack = false;

  @override
  void initState() {
    super.initState();
    _initStockfish();

    FlutterOverlayWindow.overlayListener.listen((event) {
      if (event is String && event.contains('/')) {
        // Определяем цвет по активной стороне в FEN (после первого пробела идет 'w' или 'b')
        final parts = event.split(' ');
        if (parts.length > 1) {
          isBlack = parts[1] == 'b';
        }
        _analyzeFen(event);
      }
    });
  }

  Future<void> _initStockfish() async {
    await _stockfish.start();
    _stockfish.stream.listen((line) {
      if (line.startsWith('bestmove')) {
        final parts = line.split(' ');
        if (parts.length > 1 && parts[1].length >= 4) {
          setState(() {
            bestMove = parts[1];
          });
        }
      }
    });
  }

  void _analyzeFen(String fen) {
    _stockfish.sendCommand('stop');
    _stockfish.sendCommand('position fen $fen');
    _stockfish.sendCommand('go depth 15');
  }

  @override
  void dispose() {
    _stockfish.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (bestMove == null) return const SizedBox.shrink();

    final size = MediaQuery.of(context).size;

    return IgnorePointer(
      child: CustomPaint(
        size: Size(size.width, size.height),
        painter: ArrowPainter(move: bestMove!, isBlack: isBlack),
      ),
    );
  }
}

class ArrowPainter extends CustomPainter {
  final String move;
  final bool isBlack;

  ArrowPainter({required this.move, required this.isBlack});

  @override
  void paint(Canvas canvas, Size size) {
    // Подстройте эти коэффициенты под расположение доски на вашем экране
    final double boardTop = size.height * 0.25;
    final double boardLeft = size.width * 0.04;
    final double boardWidth = size.width * 0.92;
    final double cellSize = boardWidth / 8;

    Offset getSquareCenter(String square) {
      int file = square.codeUnitAt(0) - 'a'.codeUnitAt(0);
      int rank = 8 - int.parse(square[1]);

      if (isBlack) {
        file = 7 - file;
        rank = 7 - rank;
      }

      return Offset(
        boardLeft + (file + 0.5) * cellSize,
        boardTop + (rank + 0.5) * cellSize,
      );
    }

    final from = getSquareCenter(move.substring(0, 2));
    final to = getSquareCenter(move.substring(2, 4));

    final paint = Paint()
      ..color = Colors.greenAccent.withOpacity(0.8)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(from, to, paint);

    // Рисуем наконечник стрелки
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    const arrowLength = 24.0;
    const arrowAngle = 0.5;

    final path = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(
        to.dx - arrowLength * math.cos(angle - arrowAngle),
        to.dy - arrowLength * math.sin(angle - arrowAngle),
      )
      ..moveTo(to.dx, to.dy)
      ..lineTo(
        to.dx - arrowLength * math.cos(angle + arrowAngle),
        to.dy - arrowLength * math.sin(angle + arrowAngle),
      );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant ArrowPainter oldDelegate) {
    return oldDelegate.move != move || oldDelegate.isBlack != isBlack;
  }
}
