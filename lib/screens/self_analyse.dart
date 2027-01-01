import 'dart:math';
import 'package:dartchess/dartchess.dart' hide Board, File;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../analysis.dart';
import '../config.dart';
import '../engine.dart';
import '../move_tree.dart';
import '../theme.dart';
import '../widgets/board.dart';
import '../widgets/import_dialog.dart';

class SelfAnalyseScreen extends StatefulWidget {
  const SelfAnalyseScreen({super.key});
  @override
  State<SelfAnalyseScreen> createState() => _SelfState();
}

class _SelfState extends State<SelfAnalyseScreen> {
  MoveNode _root = MoveNode(Chess.initial);
  late MoveNode _node = _root;
  int _gen = 0, _reached = 0;
  String? _sel, _threat;
  List<Line> _lines = [];
  bool _flip = false;
  final _opt = {
    'Sounds': true,
    'Evaluation Bar': true,
    'Suggestion Arrows': false,
    'Threat Arrows': false,
    'Engine Lines': true,
  };

  Position get _pos => _node.pos;

  @override
  void initState() {
    super.initState();
    _think();
  }

  @override
  void dispose() {
    _gen++;
    Engine.instance.stop();
    super.dispose();
  }

  Future<void> _think() async {
    final gen = ++_gen;
    bool stale() => gen != _gen;
    final node = _node;
    final pos = node.pos;
    Engine.instance.stop();
    setState(() {
      _lines = [];
      _reached = 0;
      _threat = null;
    });
    if (pos.isGameOver) return;
    try {
      await Engine.instance.init();
      if (_opt['Threat Arrows']! && !pos.isCheck) {
        // Same position with the turn passed: the best move is the threat.
        final f = pos.fen.split(' ');
        f[1] = f[1] == 'w' ? 'b' : 'w';
        f[3] = '-';
        final t = await Engine.instance.evaluate(f.join(' '), 8, stale: stale);
        if (!stale()) setState(() => _threat = t.best);
      }
      await Engine.instance.evaluate(pos.fen, AppConfig.selfDepth, multiPv: 2, stale: stale, onUpdate: (lines, depth) {
        if (!stale()) {
          setState(() {
            _lines = lines;
            _reached = depth;
            if (lines.isNotEmpty) node.eval = scoreText(lines.first, pos.turn);
          });
        }
      });
    } catch (e) {
      if (!stale() && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Engine error: $e')));
      }
    }
  }

  void _goto(MoveNode? node) {
    if (node == null || node == _node) return;
    setState(() {
      for (var n = node; n.parent != null; n = n.parent!) {
        n.parent!.last = n;
      }
      _node = node;
      _sel = null;
    });
    _think();
  }

  void _reset(MoveNode root) {
    setState(() {
      _root = _node = root;
      _sel = null;
    });
    _think();
  }

  Future<void> _tap(String sq) async {
    final from = _sel;
    if (from != null) {
      final a = Square.fromName(from), b = Square.fromName(sq);
      final promo = _pos.board.pieceAt(a)?.role == Role.pawn && (sq[1] == '8' || sq[1] == '1');
      var move = _pos.normalizeMove(NormalMove(from: a, to: b, promotion: promo ? Role.queen : null));
      if (_pos.isLegal(move)) {
        if (promo) {
          final role = await showDialog<Role>(
            context: context,
            builder: (c) => SimpleDialog(title: const Text('Promote to'), children: [
              for (final r in [Role.queen, Role.rook, Role.bishop, Role.knight])
                SimpleDialogOption(onPressed: () => Navigator.pop(c, r), child: Text(r.name)),
            ]),
          );
          if (role == null || !mounted) return;
          move = NormalMove(from: a, to: b, promotion: role);
        }
        if (_opt['Sounds']!) SystemSound.play(SystemSoundType.click);
        _goto(_node.play(move as NormalMove));
        return;
      }
    }
    setState(() => _sel = _pos.board.pieceAt(Square.fromName(sq))?.color == _pos.turn ? sq : null);
  }

  Future<void> _load() async {
    final g = await showDialog<Imported>(context: context, builder: (_) => const ImportDialog());
    if (g == null || !mounted) return;
    final game = g.isFen ? null : PgnGame.parsePgn(g.text);
    final root = MoveNode(game == null
        ? Chess.fromSetup(Setup.parseFen(g.text))
        : PgnGame.startingPosition(game.headers));
    // Variations in the PGN become branches of the tree.
    void add(PgnNode<PgnNodeData> from, MoveNode node) {
      for (final child in from.children) {
        final move = node.pos.parseSan(child.data.san);
        if (move is NormalMove) add(child, node.play(move));
      }
    }

    if (game != null) add(game.moves, root);
    _reset(root);
  }

  String get _pgn {
    final fen = _root.pos.fen;
    final header = fen == Chess.initial.fen ? '' : '[SetUp "1"]\n[FEN "$fen"]\n\n';
    return '$header${_root.movetext()}';
  }

  Widget _chip(MoveNode n, bool first) => InkWell(
        onTap: () => _goto(n),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          color: n == _node ? Colors.white24 : null,
          child: Text.rich(TextSpan(text: n.label(first), children: [
            if (n.eval != null) TextSpan(text: ' ${n.eval}', style: const TextStyle(fontSize: 11, color: brass)),
          ])),
        ),
      );

  /// One wrapped row per stretch of moves; variations are indented under the move they replace.
  List<Widget> _tree(MoveNode node, int depth, [List<Widget> start = const []]) {
    final rows = <Widget>[];
    var chips = [...start];
    void flush() {
      if (chips.isEmpty) return;
      rows.add(Padding(padding: EdgeInsets.only(left: 14.0 * depth), child: Wrap(children: chips)));
      chips = [];
    }

    while (node.children.isNotEmpty) {
      final main = node.children.first;
      chips.add(_chip(main, chips.isEmpty));
      if (node.children.length > 1) {
        flush();
        for (final v in node.children.skip(1)) {
          rows.addAll(_tree(v, depth + 1, [_chip(v, true)]));
        }
      }
      node = main;
    }
    flush();
    return rows;
  }

  void _options() => showModalBottomSheet<void>(
        context: context,
        builder: (c) {
          Widget item(IconData icon, String label, VoidCallback run) => ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () {
                  Navigator.pop(c);
                  run();
                },
              );
          return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              item(Icons.screen_rotation_alt, 'Flip board', () => setState(() => _flip = !_flip)),
              item(Icons.copy, 'Copy PGN', () => Clipboard.setData(ClipboardData(text: _pgn))),
              item(Icons.refresh, 'New analysis', () {
                _reset(MoveNode(Chess.initial));
              }),
            ]),
          );
        },
      );

  Future<void> _settings() async {
    await showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Assistance'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final k in _opt.keys)
                SwitchListTile(title: Text(k), value: _opt[k]!, onChanged: (v) => set(() => _opt[k] = v)),
            ]),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Save'))],
        ),
      ),
    );
    if (mounted) _think();
  }

  Widget _button(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon), Text(label)]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final node = _node;
    final top = _lines.isEmpty ? null : _lines.first;
    final sign = _pos.turn == Side.white ? 1 : -1;
    final share = top == null
        ? .5
        : top.mate != null
            ? (top.mate! * sign > 0 ? 1.0 : 0.0)
            : 1 / (1 + exp(-0.00368208 * sign * top.cp!));
    (String, String, Color)? arrow(String? uci, Color color) =>
        uci == null || uci.length < 4 ? null : (uci.substring(0, 2), uci.substring(2, 4), color);
    return WoodScaffold(
        title: 'Analysis',
        veiled: true,
        actions: [
          Center(child: Text('Depth $_reached/${AppConfig.selfDepth}')),
          IconButton(onPressed: _settings, icon: const Icon(Icons.settings)),
        ],
        body: Column(children: [
          Expanded(
            child: ListView(children: [
              Material(color: veil, child: Column(children: [
              ListTile(
                dense: true,
                title: const Text('White – Black *', style: TextStyle(fontSize: 18)),
                trailing: IconButton(onPressed: _load, icon: const Icon(Icons.edit)),
              ),
              if (_opt['Evaluation Bar']!)
                Container(
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: const Color(0xFF4A4846),
                  child: Stack(fit: StackFit.expand, children: [
                    FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: share,
                        child: const ColoredBox(color: Colors.white)),
                    if (top != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(scoreText(top, _pos.turn),
                            style: TextStyle(color: share > .15 ? Colors.black : Colors.white)),
                      ),
                  ]),
                ),
              if (_opt['Engine Lines']!)
                for (final l in _lines)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    child: Row(children: [
                      Container(
                        width: 62,
                        padding: const EdgeInsets.all(4),
                        color: Colors.white,
                        child: Text(scoreText(l, _pos.turn),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(pvText(_pos, l.pv), maxLines: 1, softWrap: false)),
                    ]),
                  ),
              const SizedBox(height: 8),
              ])),
              Board(
                fen: _pos.fen,
                flipped: _flip,
                onTap: _tap,
                marks: [if (node.from != null) node.from!, if (node.to != null) node.to!, if (_sel != null) _sel!],
                dots: _sel == null
                    ? const []
                    : [for (final s in _pos.legalMovesOf(Square.fromName(_sel!)).squares) s.name],
                arrows: [
                  if (_opt['Suggestion Arrows']!) ?arrow(top?.pv.first, const Color(0xBB4C9A2A)),
                  if (_opt['Threat Arrows']!) ?arrow(_threat, const Color(0xBBC0392B)),
                ],
              ),
              Material(
                color: veil,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(_pos.isCheckmate ? 'Analysis Tree  •  Checkmate' : 'Analysis Tree',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    InkWell(
                      onTap: () => _goto(_root),
                      child: const Padding(padding: EdgeInsets.all(6), child: Text('Start')),
                    ),
                    ..._tree(_root, 0),
                  ]),
                ),
              ),
            ]),
          ),
          Material(
            color: veil,
            child: Row(children: [
              _button(Icons.list, 'Options', _options),
              _button(Icons.chevron_left, 'Back', () => _goto(_node.parent)),
              _button(Icons.chevron_right, 'Forward',
                  () => _goto(_node.last ?? _node.children.firstOrNull)),
            ]),
          ),
        ]),
      );
  }
}
