import 'package:flutter/material.dart';
import 'package:multistockfish/multistockfish.dart';
import 'package:flutter_chess_board/flutter_chess_board.dart';
import 'dart:math' as math;

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Шахматы + Stockfish 19',
      theme: ThemeData(
        useMaterial3: false, 
        brightness: Brightness.dark,
      ),
      home: const ChessScreen(),
    );
  }
}

class ChessScreen extends StatefulWidget {
  const ChessScreen({super.key});
  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen> {
  Stockfish? _engine;
  final ChessBoardController _boardController = ChessBoardController();
  String _bestMove = "Ожидание движка...";
  bool _engineReady = false;
  bool _isBotThinking = false;
  int _currentDepth = 10; 

  // Переменные для стрелки
  String? _arrowFrom;
  String? _arrowTo;

  @override
  void initState() {
    super.initState();
    _initEngine();
  }

  Future<void> _initEngine() async {
    try {
      _engine = await Stockfish.create();
      _engine!.stdout.listen((line) {
        if (line.startsWith("bestmove")) {
          setState(() => _bestMove = line);
          if (_isBotThinking) {
            _makeBotMove(line);
          }
        }
      });
      _engine!.stdin = 'isready';
      setState(() {
        _engineReady = true;
        _bestMove = "Движок готов. Твой ход (белые).";
      });
    } catch (e) {
      setState(() => _bestMove = "Ошибка движка: $e");
    }
  }

  void _askStockfish() {
    if (!_engineReady || _engine == null) return;
    final fen = _boardController.getFen();
    _engine!.stdin = 'position fen $fen';
    _engine!.stdin = 'go depth $_currentDepth';
    setState(() {
      _bestMove = "Анализ...";
      _arrowFrom = null; // Сбрасываем старую стрелку
      _arrowTo = null;
    });
  }

  void _triggerBot() {
    if (!_engineReady || _engine == null || _isBotThinking) return;
    if (_boardController.game.turn.toString() == "Color.WHITE") return;

    setState(() {
      _isBotThinking = true;
      _bestMove = "Бот думает...";
    });
    
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted) return;
      final fen = _boardController.getFen();
      _engine!.stdin = 'position fen $fen';
      _engine!.stdin = 'go depth $_currentDepth';
    });
  }

  void _makeBotMove(String line) {
    final parts = line.split(' ');
    if (parts.length > 1 && parts[1] != '(none)') {
      final moveStr = parts[1]; 
      final from = moveStr.substring(0, 2); 
      final to = moveStr.substring(2, 4);   
      
      setState(() {
        try {
          // Показываем стрелку хода бота (потом можно скрыть)
          _arrowFrom = from;
          _arrowTo = to;

          _boardController.game.move({'from': from, 'to': to});
          _boardController.loadFen(_boardController.game.fen);
          _bestMove = "Бот сыграл: $moveStr. Твой ход.";
        } catch (e) {
          _bestMove = "Ошибка хода: $e";
        }
        _isBotThinking = false;
      });
    }
  }

  void _undoMove() {
    if (_boardController.game.history.isNotEmpty) {
      setState(() {
        _boardController.game.undo();
        _boardController.loadFen(_boardController.game.fen);
        _bestMove = "Ход отменен.";
        _arrowFrom = null;
        _arrowTo = null;
      });
    }
  }

  void _resetBoard() {
    setState(() {
      _boardController.game.reset();
      _boardController.loadFen(_boardController.game.fen);
      _bestMove = "Доска сброшена.";
      _isBotThinking = false;
      _arrowFrom = null;
      _arrowTo = null;
    });
  }

  // Функция для рисования стрелки поверх доски
  void _drawArrow(Canvas canvas, Size size) {
    if (_arrowFrom == null || _arrowTo == null) return;

    final double squareSize = size.width / 8;
    
    // Преобразуем координаты (например 'e2') в координаты на экране
    Offset getCoords(String square) {
      int file = square.codeUnitAt(0) - 97; // 'a' = 0, 'b' = 1...
      int rank = 8 - int.parse(square[1]);   // '8' = 0, '1' = 7...
      return Offset((file + 0.5) * squareSize, (rank + 0.5) * squareSize);
    }

    final from = getCoords(_arrowFrom!);
    final to = getCoords(_arrowTo!);

    final paintLine = Paint()
      ..color = Colors.green.withOpacity(0.7)
      ..strokeWidth = squareSize * 0.15
      ..strokeCap = StrokeCap.round;

    final paintHead = Paint()
      ..color = Colors.green.withOpacity(0.7)
      ..style = PaintingStyle.fill;

    // Рисуем линию
    canvas.drawLine(from, to, paintLine);

    // Рисуем наконечник
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    final headSize = squareSize * 0.3;
    
    final path = Path();
    path.moveTo(to.dx, to.dy);
    path.lineTo(to.dx - headSize * math.cos(angle - math.pi / 6), to.dy - headSize * math.sin(angle - math.pi / 6));
    path.lineTo(to.dx - headSize * math.cos(angle + math.pi / 6), to.dy - headSize * math.sin(angle + math.pi / 6));
    path.close();

    canvas.drawPath(path, paintHead);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stockfish 19 Бот')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                // Сама доска
                ChessBoard(
                  controller: _boardController,
                  boardColor: BoardColor.brown,
                  onMove: () {
                    setState(() {
                      _arrowFrom = null; // Убираем старую стрелку при новом ходе
                      _arrowTo = null;
                    }); 
                    _triggerBot();
                  },
                ),
                // Слой для стрелки (не мешает нажатиям)
                IgnorePointer(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: ArrowPainter(
                      from: _arrowFrom,
                      to: _arrowTo,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.undo, color: Colors.white),
                      onPressed: _undoMove,
                      tooltip: 'Отменить ход',
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      onPressed: _resetBoard,
                      tooltip: 'Начать заново',
                    ),
                    ElevatedButton(
                      onPressed: _engineReady ? _askStockfish : null,
                      child: const Text('Подсказка'),
                    ),
                    ElevatedButton(
                      onPressed: (_engineReady && !_isBotThinking && _boardController.game.turn.toString() == "Color.BLACK") 
                          ? _triggerBot 
                          : null,
                      child: const Text('Ход Бота'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Уровень: "),
                    DropdownButton<int>(
                      value: _currentDepth,
                      dropdownColor: Colors.grey[900],
                      onChanged: (int? newValue) {
                        if (newValue != null) {
                          setState(() {
                            _currentDepth = newValue;
                          });
                        }
                      },
                      items: List.generate(15, (index) {
                        int level = index + 1;
                        return DropdownMenuItem<int>(
                          value: level,
                          child: Text("$level"),
                        );
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _bestMove,
                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _engine?.dispose();
    super.dispose();
  }
}

// Класс для отрисовки стрелки
class ArrowPainter extends CustomPainter {
  final String? from;
  final String? to;

  ArrowPainter({this.from, this.to});

  @override
  void paint(Canvas canvas, Size size) {
    if (from == null || to == null) return;

    final double squareSize = size.width / 8;
    
    Offset getCoords(String square) {
      int file = square.codeUnitAt(0) - 97; 
      int rank = 8 - int.parse(square[1]);   
      return Offset((file + 0.5) * squareSize, (rank + 0.5) * squareSize);
    }

    final start = getCoords(from!);
    final end = getCoords(to!);

    final paintLine = Paint()
      ..color = Colors.green.withOpacity(0.6)
      ..strokeWidth = squareSize * 0.2
      ..strokeCap = StrokeCap.round;

    final paintHead = Paint()
      ..color = Colors.green.withOpacity(0.6)
      ..style = PaintingStyle.fill;

    canvas.drawLine(start, end, paintLine);

    final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
    final headSize = squareSize * 0.35;
    
    final path = Path();
    path.moveTo(end.dx, end.dy);
    path.lineTo(end.dx - headSize * math.cos(angle - math.pi / 6), end.dy - headSize * math.sin(angle - math.pi / 6));
    path.lineTo(end.dx - headSize * math.cos(angle + math.pi / 6), end.dy - headSize * math.sin(angle + math.pi / 6));
    path.close();

    canvas.drawPath(path, paintHead);
  }

  @override
  bool shouldRepaint(covariant ArrowPainter oldDelegate) {
    return oldDelegate.from != from || oldDelegate.to != to;
  }
}
