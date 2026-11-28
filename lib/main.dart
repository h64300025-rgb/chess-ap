import 'package:flutter/material.dart';
import 'package:multistockfish/multistockfish.dart';
import 'package:flutter_chess_board/flutter_chess_board.dart';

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
    setState(() => _bestMove = "Анализ...");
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

  // НОВАЯ ФУНКЦИЯ: Отмена последнего хода
  void _undoMove() {
    if (_boardController.game.history.isNotEmpty) {
      setState(() {
        _boardController.game.undo();
        _boardController.loadFen(_boardController.game.fen);
        _bestMove = "Ход отменен.";
      });
    }
  }

  // НОВАЯ ФУНКЦИЯ: Сброс доски в начальную позицию
  void _resetBoard() {
    setState(() {
      _boardController.game.reset();
      _boardController.loadFen(_boardController.game.fen);
      _bestMove = "Доска сброшена.";
      _isBotThinking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stockfish 19 Бот')),
      body: Column(
        children: [
          Expanded(
            child: ChessBoard(
              controller: _boardController,
              boardColor: BoardColor.brown,
              onMove: () {
                setState(() {}); 
                _triggerBot();
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                // ВЕРХНИЙ РЯД: Кнопки управления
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
                // НИЖНИЙ РЯД: Выбор уровня и статус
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
