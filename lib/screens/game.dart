import 'package:dartchess/dartchess.dart' hide Board, File;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../widgets/board.dart';

/// Two players on one phone.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, this.start});
  final Position? start;
  @override
  State<GameScreen> createState() => _GameState();
}

class _GameState extends State<GameScreen> {
  late final List<Position> _history = [widget.start ?? Chess.initial];
  final List<String> _sans = [];
  final List<List<String>> _marks = [];
  int _i = 0; // position on screen
  String? _selected;
  Side? _resigned;
  bool _rotates = false;
  Position get _pos => _history[_i];

  bool get _over => _resigned != null || _pos.isCheckmate || _pos.isStalemate || _pos.isInsufficientMaterial;

  /// Tapped square -> move target. Castling is shown on g/c, not on the rook.
  Map<String, Square> get _targets {
    final out = <String, Square>{};
    if (_selected == null) return out;
    for (final to in _pos.legalMovesOf(Square.fromName(_selected!)).squares) {
      final castle = _pos.board.pieceAt(to)?.color == _pos.turn;
      out[castle ? '${to.name[0] == 'h' ? 'g' : 'c'}${to.name[1]}' : to.name] = to;
    }
    return out;
  }

  void _go(int n) => setState(() {
        _i = n.clamp(0, _sans.length);
        _selected = null;
      });

  Future<void> _tap(String sq) async {
    final to = _targets[sq];
    if (to == null) {
      final own = _pos.board.pieceAt(Square.fromName(sq))?.color == _pos.turn;
      return setState(() => _selected = own ? sq : null);
    }
    final from = _selected!;
    final pawn = _pos.board.pieceAt(Square.fromName(from))?.role == Role.pawn;
    Role? promotion;
    if (pawn && (sq[1] == '1' || sq[1] == '8')) {
      final color = _pos.turn == Side.white ? 'w' : 'b';
      promotion = await showDialog<Role>(
        context: context,
        builder: (c) => SimpleDialog(title: const Text('Promote to'), children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final r in [Role.queen, Role.rook, Role.bishop, Role.knight])
              IconButton(
                  onPressed: () => Navigator.pop(c, r),
                  icon: Image.asset('assets/pieces/$color${r.letter}.png', width: 44)),
          ]),
        ]),
      );
      if (promotion == null || !mounted) return;
    }
    final (next, san) = _pos.makeSan(NormalMove(from: Square.fromName(from), to: to, promotion: promotion));
    setState(() {
      // A move made after going back replaces the later moves.
      _history.removeRange(_i + 1, _history.length);
      _sans.removeRange(_i, _sans.length);
      _marks.removeRange(_i, _marks.length);
      _history.add(next);
      _sans.add(san);
      _marks.add([from, sq]);
      _i++;
      _selected = null;
    });
  }

  String get _status {
    if (_resigned != null) {
      return _resigned == Side.white ? 'White resigns. Black wins' : 'Black resigns. White wins';
    }
    final side = _pos.turn == Side.white ? 'White' : 'Black';
    if (_pos.isCheckmate) return 'Checkmate. ${_pos.turn == Side.white ? 'Black' : 'White'} wins';
    if (_pos.isStalemate) return 'Stalemate. Draw';
    if (_pos.isInsufficientMaterial) return 'Draw: not enough material';
    return _pos.isCheck ? '$side is in check' : '$side to move';
  }

  String _numbered(int i) {
    final start = _history.first;
    final ply = i + (start.turn == Side.white ? 0 : 1);
    final n = start.fullmoves + ply ~/ 2;
    if (ply.isEven) return '$n. ${_sans[i]}';
    return i == 0 ? '$n... ${_sans[i]}' : _sans[i];
  }

  String get _pgn {
    final last = _history.last;
    var result = '*';
    if (_resigned != null) {
      result = _resigned == Side.white ? '0-1' : '1-0';
    } else if (last.isCheckmate) {
      result = last.turn == Side.white ? '0-1' : '1-0';
    } else if (last.isStalemate || last.isInsufficientMaterial) {
      result = '1/2-1/2';
    }
    final header = widget.start == null ? '' : '[SetUp "1"]\n[FEN "${_history.first.fen}"]\n\n';
    return '$header${[for (var i = 0; i < _sans.length; i++) _numbered(i), result].join(' ')}';
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _resign() async {
    final side = _history.last.turn;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${side == Side.white ? 'White' : 'Black'} resigns?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Resign')),
        ],
      ),
    );
    if (yes == true && mounted) {
      _go(_sans.length);
      setState(() => _resigned = side);
    }
  }

  void _options() => showModalBottomSheet(
        context: context,
        builder: (c) {
          Widget item(IconData icon, String text, VoidCallback? run) => ListTile(
                enabled: run != null,
                leading: Icon(icon),
                title: Text(text),
                onTap: () {
                  Navigator.pop(c);
                  run!();
                },
              );
          final last = _history.last;
          final ended = _resigned != null || last.isCheckmate || last.isStalemate || last.isInsufficientMaterial;
          return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              item(Icons.flag, 'Resign', ended ? null : _resign),
              item(Icons.screen_rotation, _rotates ? 'Disable Board Rotates' : 'Enable Board Rotates',
                  () => setState(() => _rotates = !_rotates)),
              item(Icons.copy, 'Copy PGN', () {
                Clipboard.setData(ClipboardData(text: _pgn));
                _toast('PGN copied');
              }),
              item(Icons.refresh, 'New game', () => setState(() {
                    _history.length = 1;
                    _sans.clear();
                    _marks.clear();
                    _i = 0;
                    _selected = null;
                    _resigned = null;
                  })),
            ]),
          );
        },
      );

  Widget _player(Side side) {
    int count(Position p, Side s, Role r) => p.board.bySide(s).intersect(p.board.byRole(r)).size;
    final other = side == Side.white ? 'b' : 'w';
    final taken = <Role>[
      for (var k = 0; k < _i; k++)
        if (_history[k].turn == side)
          for (final r in Role.values)
            if (count(_history[k + 1], side.opposite, r) < count(_history[k], side.opposite, r)) r,
    ];
    const value = {Role.pawn: 1, Role.knight: 3, Role.bishop: 3, Role.rook: 5, Role.queen: 9, Role.king: 0};
    int material(Side s) => Role.values.fold(0, (sum, r) => sum + count(_pos, s, r) * value[r]!);
    final lead = material(side) - material(side.opposite);
    return Panel(
      padding: 10,
      child: Row(children: [
        Text(side == Side.white ? 'White' : 'Black', style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(children: [
            for (final r in taken)
              Container(color: cream, child: Image.asset('assets/pieces/$other${r.letter}.png', width: 18)),
          ]),
        ),
        if (lead > 0) Text('+$lead'),
      ]),
    );
  }

  Widget _barButton(IconData icon, String text, VoidCallback? run) => Expanded(
        child: TextButton(
          onPressed: run,
          style: TextButton.styleFrom(foregroundColor: cream),
          child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon), Text(text)]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final flipped = _rotates && _pos.turn == Side.black;
    return WoodScaffold(
      title: 'Play with Friend',
      body: Column(children: [
        Container(
          height: 44,
          width: double.infinity,
          color: const Color(0xDD2B180C),
          alignment: Alignment.centerLeft,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(children: [
              for (var i = 0; i < _sans.length; i++)
                TextButton(
                  onPressed: () => _go(i + 1),
                  style: TextButton.styleFrom(
                      foregroundColor: cream, backgroundColor: _i == i + 1 ? Colors.white24 : null),
                  child: Text(_numbered(i)),
                ),
            ]),
          ),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                _player(flipped ? Side.white : Side.black),
                Panel(
                  padding: 6,
                  child: Board(
                    fen: _pos.fen,
                    flipped: flipped,
                    marks: [if (_i > 0) ..._marks[_i - 1], if (_selected != null) _selected!],
                    dots: _targets.keys.toList(),
                    onTap: _over ? null : _tap,
                  ),
                ),
                _player(flipped ? Side.black : Side.white),
                Panel(padding: 10, child: Center(child: Text(_status))),
              ]),
            ),
          ),
        ),
        Material(
          color: const Color(0xEE2B180C),
          child: Row(children: [
            _barButton(Icons.format_list_bulleted, 'Options', _options),
            _barButton(Icons.chevron_left, 'Back', _i > 0 ? () => _go(_i - 1) : null),
            _barButton(Icons.chevron_right, 'Forward', _i < _sans.length ? () => _go(_i + 1) : null),
          ]),
        ),
      ]),
    );
  }
}
