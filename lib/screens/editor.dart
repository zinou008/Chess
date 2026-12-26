import 'package:dartchess/dartchess.dart' hide Board, File;
import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/board.dart';
import 'game.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});
  @override
  State<EditorScreen> createState() => _EditorState();
}

class _EditorState extends State<EditorScreen> {
  static List<String> _initial() => [
        ...'rnbqkbnr'.split(''),
        ...List.filled(8, 'p'),
        ...List.filled(32, ''),
        ...List.filled(8, 'P'),
        ...'RNBQKBNR'.split(''),
      ];
  List<String> _cells = _initial();
  String _tool = ''; // '' is the eraser
  bool _white = true;

  String get _placement => List.generate(
          8, (r) => _cells.sublist(r * 8, r * 8 + 8).map((c) => c.isEmpty ? '1' : c).join())
      .join('/')
      .replaceAllMapped(RegExp('1+'), (m) => '${m[0]!.length}');

  void _play() {
    var castle = '';
    if (_cells[60] == 'K') castle += '${_cells[63] == 'R' ? 'K' : ''}${_cells[56] == 'R' ? 'Q' : ''}';
    if (_cells[4] == 'k') castle += '${_cells[7] == 'r' ? 'k' : ''}${_cells[0] == 'r' ? 'q' : ''}';
    try {
      final pos = Chess.fromSetup(Setup.parseFen(
          '$_placement ${_white ? 'w' : 'b'} ${castle.isEmpty ? '-' : castle} - 0 1'));
      Navigator.push(context, MaterialPageRoute(builder: (_) => GameScreen(start: pos)));
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Illegal position. Use one king per side, no pawns on the end ranks, '
              'and the side not moving must not be in check.')));
    }
  }

  Widget _toolButton(String piece) => Expanded(
        child: InkWell(
          onTap: () => setState(() => _tool = piece),
          child: Container(
            height: 48,
            padding: const EdgeInsets.all(4),
            color: _tool == piece ? brass : cream,
            child: piece.isEmpty
                ? const Icon(Icons.delete_outline, color: walnut)
                : Image.asset(
                    'assets/pieces/${piece == piece.toUpperCase() ? 'w' : 'b'}${piece.toLowerCase()}.png'),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => WoodScaffold(
        title: 'Custom Game',
        body: ListView(padding: const EdgeInsets.all(12), children: [
          Panel(
            padding: 6,
            child: Board(
              fen: _placement,
              marks: const [],
              onTap: (sq) => setState(
                  () => _cells[(8 - int.parse(sq[1])) * 8 + sq.codeUnitAt(0) - 97] = _tool),
            ),
          ),
          Panel(
            padding: 8,
            child: Column(children: [
              Row(children: [for (final p in 'KQRBNP'.split('')) _toolButton(p)]),
              Row(children: [for (final p in 'kqrbnp'.split('')) _toolButton(p)]),
              Row(children: [_toolButton('')]),
            ]),
          ),
          Panel(
            padding: 4,
            child: SwitchListTile(
              title: Text(_white ? 'White moves first' : 'Black moves first'),
              value: _white,
              onChanged: (v) => setState(() => _white = v),
            ),
          ),
          Row(children: [
            Expanded(
                child: OutlinedButton(
                    onPressed: () => setState(() => _cells = List.filled(64, '')), child: const Text('Clear'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton(
                    onPressed: () => setState(() => _cells = _initial()), child: const Text('Reset'))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton(onPressed: _play, child: const Text('Play'))),
          ]),
        ]),
      );
}
