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
        useMaterial3: false, // Отключаем новый дизайн, чтобы не было ошибок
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
        _bestMove = "Движок готов. Сделай ход.";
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stockfish 19')),
      body: Column(
        children: [
          Expanded(
            child: ChessBoard(
              controller: _boardController,
              boardColor: BoardColor.brown,
              onMove: () => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                ElevatedButton(
                  onPressed: _engineReady ? _askStockfish : null,
                  child: Text(_engineReady ? 'Ход Stockfish' : 'Загрузка...'),
                ),
                const SizedBox(height: 8),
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
