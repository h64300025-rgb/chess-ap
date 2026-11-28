import 'package:flutter/material.dart';
import 'package:chess_board/chess_board.dart';
import 'package:multistockfish/multistockfish.dart';
import 'package:chess/chess.dart' as chess;

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chess Analyzer',
      theme: ThemeData.dark(useMaterial3: false), // Отключаем баги Material 3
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
  final BoardController _boardController = BoardController();
  String _bestMove = "Ожидание движка...";
  bool _engineReady = false;
  bool _botThinking = false;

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
          if (_botThinking) {
            _makeBotMove(line);
          }
        }
      });
      _engine!.stdin = 'isready';
      setState(() {
        _engineReady = true;
        _bestMove = "Движок готов.";
      });
    } catch (e) {
      setState(() => _bestMove = "Ошибка движка: $e");
    }
  }

  void _askStockfish() {
    if (!_engineReady || _engine == null) return;
    final fen = _boardController.game.fen;
    _engine!.stdin = 'position fen $fen';
    _engine!.stdin = 'go depth 10';
    setState(() => _bestMove = "Анализ...");
  }

  void _playAgainstBot() async {
    if (!_engineReady || _engine == null) return;
    setState(() {
      _botThinking = true;
      _bestMove = "Бот думает...";
    });
    
    // Небольшая задержка, чтобы бот не ходил мгновенно
    await Future.delayed(const Duration(seconds: 1));
    
    final fen = _boardController.game.fen;
    _engine!.stdin = 'position fen $fen';
    _engine!.stdin = 'go depth 10';
  }

  void _makeBotMove(String line) {
    // Парсим строку "bestmove e2e4" и делаем ход
    final parts = line.split(' ');
    if (parts.length > 1 && parts[1] != '(none)') {
      final moveStr = parts[1];
      final from = moveStr.substring(0, 2);
      final to = moveStr.substring(2, 4);
      
      setState(() {
        _boardController.makeMove(from, to);
        _botThinking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stockfish 19 Бот')),
      body: Column(
        children: [
          Expanded(
            child: ChessBoardWidget(
              controller: _boardController,
              onMove: () {
                setState(() {});
                // Если играем с ботом, он отвечает
                if (_botThinking == false && _engineReady) {
                  _playAgainstBot();
                }
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            color: const Color(0xFF2C2C2C),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _boardController.reset();
                        });
                      },
                      child: const Text('Сброс'),
                    ),
                    ElevatedButton(
                      onPressed: _engineReady ? _askStockfish : null,
                      child: const Text('Подсказка'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _bestMove,
                  style: const TextStyle(color: Colors.greenAccent, fontFamily: 'monospace'),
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
