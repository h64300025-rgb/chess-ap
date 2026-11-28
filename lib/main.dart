import 'package:flutter/material.dart';
import 'package:multistockfish/multistockfish.dart';
import 'package:flutter_chess_board/flutter_chess_board.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chess Analyzer',
      theme: ThemeData(
        brightness: Brightness.dark,
        // УБРАЛИ CONST ЗДЕСЬ
        scaffoldBackgroundColor: Color(0xFF1E1E1E), 
        // УБРАЛИ CONST ЗДЕСЬ
        appBarTheme: AppBarTheme(backgroundColor: Color(0xFF2C2C2C)), 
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
    final fen = _boardController.getFen();
    _engine!.stdin = 'position fen $fen';
    _engine!.stdin = 'go depth 15';
    setState(() => _bestMove = "Анализ...");
  }

  void _undoMove() {
    if (_boardController.game.history.isNotEmpty) {
      setState(() {
        _boardController.game.undo();
        _boardController.loadFen(_boardController.game.fen);
      });
    }
  }

  void _resetBoard() {
    setState(() {
      _boardController.game.reset();
      _boardController.loadFen(_boardController.game.fen);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stockfish 19 Аналитик')),
      body: Column(
        children: [
          Expanded(
            child: ChessBoard(
              controller: _boardController,
              boardColor: BoardColor.brown,
              onMove: () => setState(() {}),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            // УБРАЛИ CONST ЗДЕСЬ
            color: Color(0xFF2C2C2C), 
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
                    ElevatedButton.icon(
                      onPressed: _engineReady ? _askStockfish : null,
                      icon: const Icon(Icons.computer),
                      label: const Text('Ход Stockfish'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _bestMove,
                  style: const TextStyle(
                    fontSize: 14,
                    fontFamily: 'monospace',
                    color: Colors.greenAccent,
                  ),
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
