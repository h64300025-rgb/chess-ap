import 'package:flutter/material.dart';
import 'package:multistockfish/multistockfish.dart';
import 'package:flutter_chess_board/flutter_chess_board.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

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

  String? _engineArrowFrom;
  String? _engineArrowTo;
  
  bool _isDrawingMode = false;
  String? _userArrowFrom;
  String? _userArrowTo;

  final FlutterTts _flutterTts = FlutterTts();
  bool _isVoiceEnabled = true;
  
  // НОВЫЕ ПЕРЕМЕННЫЕ ДЛЯ ОЦЕНКИ
  double _lastEvaluation = 0.0;
  String _moveQuality = "";
  bool _isEvaluatingUserMove = false;

  @override
  void initState() {
    super.initState();
    _initTts();
    _initEngine();
  }

  Future<void> _initTts() async {
    await _flutterTts.setLanguage("ru-RU");
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
  }

  Future<void> _initEngine() async {
    try {
      _engine = await Stockfish.create();
      _engine!.stdout.listen((line) {
        // Обработка оценки от движка
        if (line.startsWith("info") && line.contains("score cp")) {
          final parts = line.split(' ');
          final scoreIndex = parts.indexOf("cp");
          if (scoreIndex != -1 && scoreIndex + 1 < parts.length) {
            double score = double.parse(parts[scoreIndex + 1]) / 100.0;
            // Если ход черных, оценка инвертируется
            if (_boardController.game.turn.toString() == "Color.BLACK") {
              score = -score;
            }
            
            if (_isEvaluatingUserMove) {
              _lastEvaluation = score;
              _isEvaluatingUserMove = false;
            }
          }
        }

        // Обработка лучшего хода
        if (line.startsWith("bestmove")) {
          setState(() => _bestMove = line);
          if (_isBotThinking) {
            _makeBotMove(line);
          } else {
             // Если движок выдал ход, значит анализ для подсказки закончен
          }
        }
      });
      _engine!.stdin = 'isready';
      setState(() {
        _engineReady = true;
        _bestMove = "Движок готов. Твой ход (белые).";
        _speak("Движок готов. Твой ход.");
      });
    } catch (e) {
      setState(() => _bestMove = "Ошибка движка: $e");
    }
  }

  void _speak(String text) {
    if (_isVoiceEnabled) {
      _flutterTts.speak(text);
    }
  }

  void _askStockfish() {
    if (!_engineReady || _engine == null) return;
    final fen = _boardController.getFen();
    _engine!.stdin = 'position fen $fen';
    _engine!.stdin = 'go depth $_currentDepth';
    setState(() {
      _bestMove = "Анализ...";
      _engineArrowFrom = null;
      _engineArrowTo = null;
    });
  }

  // НОВАЯ ФУНКЦИЯ: Оценка хода игрока
  Future<void> _evaluateUserMove(double previousEval) async {
    await Future.delayed(const Duration(milliseconds: 500)); // Ждем, пока доска обновится
    final fen = _boardController.getFen();
    _isEvaluatingUserMove = true;
    _engine!.stdin = 'position fen $fen';
    _engine!.stdin = 'go depth 10'; // Глубина для быстрой оценки
    
    // Ждем немного, чтобы движок выдал оценку
    await Future.delayed(const Duration(seconds: 1)); 
    
    double diff = _lastEvaluation - previousEval;
    
    String quality = "Отлично";
    if (diff < -2.0) {
      quality = "Зевок";
    } else if (diff < -0.5) {
      quality = "Ошибка";
    } else if (diff > 0.5) {
      quality = "Блестящий ход";
    }

    setState(() {
      _moveQuality = quality;
    });
    _speak(quality);
  }

  void _triggerBot() {
    if (!_engineReady || _engine == null || _isBotThinking) return;
    if (_boardController.game.turn.toString() == "Color.WHITE") return;

    setState(() {
      _isBotThinking = true;
      _bestMove = "Бот думает...";
      _moveQuality = "";
    });
    
    _speak("Бот думает");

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
          _engineArrowFrom = from;
          _engineArrowTo = to;
          _boardController.game.move({'from': from, 'to': to});
          _boardController.loadFen(_boardController.game.fen);
          _bestMove = "Бот сыграл: $moveStr. Твой ход.";
          _speak("Бот сыграл $from $to. Твой ход.");
        } catch (e) {
          _bestMove = "Ошибка хода: $e";
        }
        _isBotThinking = false;
      });
    }
  }

  void _handlePanStart(DragStartDetails details) {
    if (!_isDrawingMode) return;
    final RenderBox box = context.findRenderObject() as RenderBox;
    final localPos = box.globalToLocal(details.globalPosition);
    final square = _getSquareFromPos(localPos, box.size.width);
    setState(() {
      _userArrowFrom = square;
      _userArrowTo = null;
    });
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (!_isDrawingMode || _userArrowFrom == null) return;
    final RenderBox box = context.findRenderObject() as RenderBox;
    final localPos = box.globalToLocal(details.globalPosition);
    final square = _getSquareFromPos(localPos, box.size.width);
    setState(() {
      _userArrowTo = square;
    });
  }

  String _getSquareFromPos(Offset pos, double boardWidth) {
    final double squareSize = boardWidth / 8;
    int file = (pos.dx / squareSize).floor();
    int rank = (pos.dy / squareSize).floor();
    if (file < 0 || file > 7 || rank < 0 || rank > 7) return "";
    String files = "abcdefgh";
    return "${files[file]}${8 - rank}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stockfish 19 Бот'),
        actions: [
          IconButton(
            icon: Icon(_isVoiceEnabled ? Icons.volume_up : Icons.volume_off),
            onPressed: () {
              setState(() {
                _isVoiceEnabled = !_isVoiceEnabled;
                if (!_isVoiceEnabled) _flutterTts.stop();
              });
            },
          ),
          IconButton(
            icon: Icon(_isDrawingMode ? Icons.edit : Icons.touch_app),
            onPressed: () {
              setState(() {
                _isDrawingMode = !_isDrawingMode;
                _userArrowFrom = null;
                _userArrowTo = null;
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return GestureDetector(
                      onPanStart: _handlePanStart,
                      onPanUpdate: _handlePanUpdate,
                      child: Stack(
                        children: [
                          AbsorbPointer(
                            absorbing: _isDrawingMode,
                            child: ChessBoard(
                              controller: _boardController,
                              boardColor: BoardColor.brown,
                              onMove: () {
                                // Запоминаем оценку до твоего хода
                                double prevEval = _lastEvaluation;
                                
                                setState(() {
                                  _engineArrowFrom = null;
                                  _engineArrowTo = null;
                                  _userArrowFrom = null;
                                  _userArrowTo = null;
                                  _bestMove = "Анализ твоего хода...";
                                }); 
                                
                                // Запускаем оценку и бота
                                _evaluateUserMove(prevEval);
                                _triggerBot();
                              },
                            ),
                          ),
                          IgnorePointer(
                            child: CustomPaint(
                              size: Size(constraints.maxWidth, constraints.maxHeight),
                              painter: ArrowPainter(
                                engineFrom: _engineArrowFrom,
                                engineTo: _engineArrowTo,
                                userFrom: _userArrowFrom,
                                userTo: _userArrowTo,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                Text(
                  _moveQuality, // Отображаем оценку хода
                  style: TextStyle(
                    fontSize: 16, 
                    fontWeight: FontWeight.bold,
                    color: _moveQuality == "Зевок" ? Colors.red : 
                           _moveQuality == "Блестящий ход" ? Colors.cyan : Colors.green
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.undo, color: Colors.white),
                      onPressed: () {
                        if (_boardController.game.history.isNotEmpty) {
                          setState(() {
                            _boardController.game.undo();
                            _boardController.loadFen(_boardController.game.fen);
                            _engineArrowFrom = null;
                            _engineArrowTo = null;
                          });
                        }
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      onPressed: () {
                        setState(() {
                          _boardController.game.reset();
                          _boardController.loadFen(_boardController.game.fen);
                          _bestMove = "Доска сброшена.";
                          _isBotThinking = false;
                          _engineArrowFrom = null;
                          _engineArrowTo = null;
                          _userArrowFrom = null;
                          _userArrowTo = null;
                        });
                      },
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
    _flutterTts.stop();
    super.dispose();
  }
}

class ArrowPainter extends CustomPainter {
  final String? engineFrom;
  final String? engineTo;
  final String? userFrom;
  final String? userTo;

  ArrowPainter({this.engineFrom, this.engineTo, this.userFrom, this.userTo});

  @override
  void paint(Canvas canvas, Size size) {
    final double squareSize = size.width / 8;
    
    Offset getCoords(String square) {
      if (square.isEmpty) return Offset.zero;
      int file = square.codeUnitAt(0) - 97; 
      int rank = 8 - int.parse(square[1]);   
      return Offset((file + 0.5) * squareSize, (rank + 0.5) * squareSize);
    }

    void drawArrow(Offset start, Offset end, ui.Color color) {
      final paintLine = Paint()
        ..color = color 
        ..strokeWidth = squareSize * 0.15 
        ..strokeCap = StrokeCap.round;

      final paintHead = Paint()
        ..color = color
        ..style = PaintingStyle.fill;

      canvas.drawLine(start, end, paintLine);

      final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
      final headSize = squareSize * 0.3; 
      
      final path = Path();
      path.moveTo(end.dx, end.dy);
      path.lineTo(end.dx - headSize * math.cos(angle - math.pi / 6), end.dy - headSize * math.sin(angle - math.pi / 6));
      path.lineTo(end.dx - headSize * math.cos(angle + math.pi / 6), end.dy - headSize * math.sin(angle + math.pi / 6));
      path.close();

      canvas.drawPath(path, paintHead);
    }

    if (engineFrom != null && engineTo != null) {
      drawArrow(getCoords(engineFrom!), getCoords(engineTo!), Colors.green.withOpacity(0.6));
    }

    if (userFrom != null && userTo != null && userTo!.isNotEmpty) {
      drawArrow(getCoords(userFrom!), getCoords(userTo!), Colors.orange.withOpacity(0.8));
    }
  }

  @override
  bool shouldRepaint(covariant ArrowPainter oldDelegate) {
    return oldDelegate.engineFrom != engineFrom || 
           oldDelegate.engineTo != engineTo ||
           oldDelegate.userFrom != userFrom ||
           oldDelegate.userTo != userTo;
  }
}
