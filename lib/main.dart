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
        primarySwatch: Colors.blueGrey,
      ),
      home: const MainMenuScreen(),
    );
  }
}

// ==========================================
// ЭКРАН 1: ГЛАВНОЕ МЕНЮ
// ==========================================
class MainMenuScreen extends StatelessWidget {
  const MainMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.computer, size: 100, color: Colors.greenAccent),
            const SizedBox(height: 20),
            const Text(
              'Stockfish 19\nАнализатор',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 50),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
                textStyle: const TextStyle(fontSize: 20),
              ),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Начать игру'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ChessScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// ЭКРАН 2: ИГРА
// ==========================================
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

  // Переменные для точек возможных ходов
  List<String> _possibleMoves = [];
  String? _selectedSquare;

  final FlutterTts _flutterTts = FlutterTts();
  bool _isVoiceEnabled = true;
  
  double _lastEvaluation = 0.0;
  String _moveQuality = "";
  ui.Color _qualityColor = Colors.white;
  IconData _qualityIcon = Icons.info;

  int _countBest = 0;
  int _countBrilliant = 0;
  int _countBlunder = 0;

  @override
  void initState() {
    super.initState();
    _initTts();
    _initEngine();
  }

  Future<void> _initTts() async {
    await _flutterTts.setLanguage("ru-RU");
    await _flutterTts.setSpeechRate(0.5);
  }

  Future<void> _initEngine() async {
    try {
      _engine = await Stockfish.create();
      _engine!.stdout.listen((line) {
        if (line.startsWith("info") && line.contains("score cp")) {
          final parts = line.split(' ');
          final scoreIndex = parts.indexOf("cp");
          if (scoreIndex != -1 && scoreIndex + 1 < parts.length) {
            double score = double.parse(parts[scoreIndex + 1]) / 100.0;
            if (_boardController.game.turn.toString() == "Color.BLACK") score = -score;
            _lastEvaluation = score;
          }
        }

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
        if (_isVoiceEnabled) _flutterTts.speak("Движок готов. Твой ход.");
      });
    } catch (e) {
      setState(() => _bestMove = "Ошибка движка: $e");
    }
  }

  // --- ЛОГИКА ВОЗМОЖНЫХ ХОДОВ ---
  void _handleTapUp(TapUpDetails details) {
    if (_isDrawingMode || !_engineReady) return;
    
    final RenderBox box = context.findRenderObject() as RenderBox;
    final localPos = box.globalToLocal(details.globalPosition);
    final square = _getSquareFromPos(localPos, box.size.width);
    
    if (square.isEmpty) return;

    final game = _boardController.game;
    final piece = game.get(square);

    // Если нажали на свою фигуру
    if (piece != null && piece.color == game.turn) {
      setState(() {
        _selectedSquare = square;
        _possibleMoves = _getMovesForSquare(square);
      });
    } else {
      // Если нажали в пустоту или на чужую фигуру, сбрасываем
      setState(() {
        _selectedSquare = null;
        _possibleMoves = [];
      });
    }
  }

  List<String> _getMovesForSquare(String square) {
    // Используем шахматную логику для получения ходов
    var game = _boardController.game;
    var moves = <String>[];
    for (var move in game.generateLegalMoves()) {
      // Проверяем, начинается ли ход с нашей клетки (например, 'e2e4')
      if (move.fromAlgebraic == square) {
        moves.add(move.toAlgebraic);
      }
    }
    return moves;
  }

  // ... (функция _evaluateUserMove остается прежней)
  Future<void> _evaluateUserMove(double previousEval) async {
    await Future.delayed(const Duration(milliseconds: 500)); 
    final fen = _boardController.getFen();
    _engine!.stdin = 'position fen $fen';
    _engine!.stdin = 'go depth 10'; 
    await Future.delayed(const Duration(seconds: 1)); 
    
    double diff = _lastEvaluation - previousEval;
    
    String quality = "Хорошо";
    ui.Color color = Colors.green;
    IconData icon = Icons.thumb_up;

    if (diff < -2.0) {
      quality = "Зевок";
      color = Colors.red;
      icon = Icons.close;
      _countBlunder++;
    } else if (diff < -0.5) {
      quality = "Ошибка";
      color = Colors.orange;
      icon = Icons.question_mark;
    } else if (diff > 0.5) {
      quality = "Блестящий ход";
      color = Colors.cyanAccent;
      icon = Icons.star;
      _countBrilliant++;
    } else if (diff > 0.1) {
      quality = "Лучший";
      color = Colors.lightGreen;
      icon = Icons.check_circle;
      _countBest++;
    }

    setState(() {
      _moveQuality = quality;
      _qualityColor = color;
      _qualityIcon = icon;
    });
    if (_isVoiceEnabled) _flutterTts.speak(quality);
    
    _checkGameStatus();
  }

  void _triggerBot() {
    if (!_engineReady || _engine == null || _isBotThinking) return;
    if (_boardController.game.turn.toString() == "Color.WHITE") return;

    setState(() {
      _isBotThinking = true;
      _bestMove = "Бот думает...";
    });
    
    if (_isVoiceEnabled) _flutterTts.speak("Бот думает");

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
          if (_isVoiceEnabled) _flutterTts.speak("Бот сыграл $from $to");
          
          // Сбрасываем точки после хода бота
          _selectedSquare = null;
          _possibleMoves = [];
        } catch (e) {
          _bestMove = "Ошибка хода: $e";
        }
        _isBotThinking = false;
      });
      
      _checkGameStatus();
    }
  }

  void _checkGameStatus() {
    var game = _boardController.game;
    String status = "";
    String title = "";

    if (game.in_checkmate) {
      title = "МАТ!";
      status = game.turn.toString() == "Color.WHITE" ? "Вы проиграли." : "Вы победили!";
    } else if (game.in_stalemate) {
      title = "ПАТ (Ничья)";
      status = "Ничья из-за отсутствия ходов.";
    } else if (game.in_draw) {
      title = "НИЧЬЯ";
      status = "Недостаточно материала или 50 ходов.";
    } else if (game.in_check) {
      if (_isVoiceEnabled) _flutterTts.speak("Шах");
      return;
    }

    if (title.isNotEmpty) {
      if (_isVoiceEnabled) _flutterTts.speak(title);
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(title, style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            content: Text(status, style: const TextStyle(fontSize: 18)),
            actions: [
              TextButton(
                child: const Text("В меню"),
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },
      );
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
        title: const Text('Stockfish 19'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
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
                _selectedSquare = null;
                _possibleMoves = [];
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            color: Colors.black26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem(Icons.check_circle, Colors.lightGreen, "$_countBest"),
                _buildStatItem(Icons.star, Colors.cyanAccent, "$_countBrilliant"),
                _buildStatItem(Icons.close, Colors.red, "$_countBlunder"),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return GestureDetector(
                      // Обработка тапа для точек
                      onTapUp: _handleTapUp,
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
                                double prevEval = _lastEvaluation;
                                setState(() {
                                  _engineArrowFrom = null;
                                  _engineArrowTo = null;
                                  _userArrowFrom = null;
                                  _userArrowTo = null;
                                  _bestMove = "Анализ...";
                                  _moveQuality = "";
                                  _selectedSquare = null;
                                  _possibleMoves = [];
                                }); 
                                _evaluateUserMove(prevEval);
                                _triggerBot();
                              },
                            ),
                          ),
                          // Слой со стрелками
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
                          // Слой с точками возможных ходов
                          IgnorePointer(
                            child: CustomPaint(
                              size: Size(constraints.maxWidth, constraints.maxHeight),
                              painter: MoveDotsPainter(
                                moves: _possibleMoves,
                                boardSize: constraints.maxWidth,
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
                if (_moveQuality.isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(_qualityIcon, color: _qualityColor, size: 28),
                      const SizedBox(width: 8),
                      Text(
                        _moveQuality,
                        style: TextStyle(
                          fontSize: 18, 
                          fontWeight: FontWeight.bold,
                          color: _qualityColor
                        ),
                      ),
                    ],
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
                            _moveQuality = "";
                            _selectedSquare = null;
                            _possibleMoves = [];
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
                          _moveQuality = "";
                          _countBest = 0;
                          _countBrilliant = 0;
                          _countBlunder = 0;
                          _selectedSquare = null;
                          _possibleMoves = [];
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

  Widget _buildStatItem(IconData icon, ui.Color color, String count) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 4),
        Text(count, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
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

  @override
  void dispose() {
    _engine?.dispose();
    _flutterTts.stop();
    super.dispose();
  }
}

// --- КЛАССЫ ДЛЯ ОТРИСОВКИ ---

class MoveDotsPainter extends CustomPainter {
  final List<String> moves;
  final double boardSize;

  MoveDotsPainter({required this.moves, required this.boardSize});

  @override
  void paint(Canvas canvas, Size size) {
    if (moves.isEmpty) return;

    final double squareSize = size.width / 8;
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.3)
      ..style = PaintingStyle.fill;

    for (var move in moves) {
      int file = move.codeUnitAt(0) - 97;
      int rank = 8 - int.parse(move[1]);
      
      double x = (file + 0.5) * squareSize;
      double y = (rank + 0.5) * squareSize;
      
      canvas.drawCircle(Offset(x, y), squareSize * 0.15, paint);
    }
  }

  @override
  bool shouldRepaint(covariant MoveDotsPainter oldDelegate) {
    return oldDelegate.moves != moves;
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
