import 'package:dartchess/dartchess.dart' hide Board, File;
import 'package:flutter/material.dart';
import '../analysis.dart';
import '../widgets/board.dart';
import '../theme.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen(this.report, {super.key});
  final List<MoveReport> report;
  @override
  State<ReviewScreen> createState() => _ReviewState();
}

class _ReviewState extends State<ReviewScreen> {
  int _ply = 0;
  /// The alternative line being played on the board, and how far into it.
  int? _alt;
  int _step = 1;

  void _go(int n) => setState(() {
        _ply = n.clamp(0, widget.report.length);
        _alt = null;
      });

  Widget _alternative(MoveReport m, Position before, int i) {
    final line = m.alts[i];
    final moves = lineMoves(before, line.pv, 8);
    final played = moves.isNotEmpty && moves.first.$2 == m.san;
    return ListTile(
      dense: true,
      selected: _alt == i,
      selectedTileColor: Colors.white12,
      leading: Container(
        width: 62,
        padding: const EdgeInsets.all(4),
        color: Colors.white,
        child: Text(scoreText(line, before.turn),
            textAlign: TextAlign.center, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
      ),
      title: Text(numbered(before, [for (final (_, san, _) in moves) san])),
      subtitle: played ? const Text('Played in the game') : null,
      onTap: moves.isEmpty
          ? null
          : () => setState(() {
                _alt = i;
                _step = 1;
              }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = _ply == 0 ? null : widget.report[_ply - 1];
    final before = m == null ? null : Chess.fromSetup(Setup.parseFen(m.before));
    final line = _alt == null ? null : lineMoves(before!, m!.alts[_alt!].pv, 8);
    final shown = line?[_step - 1];
    final squares = shown == null ? null : moveSquares(shown.$1, shown.$2);
    return WoodScaffold(
      title: 'Game review',
      body: ListView(children: [
        Card(
          color: Colors.white,
          margin: const EdgeInsets.all(12),
          child: ListTile(
            textColor: Colors.black87,
            leading: m == null ? null : Image.asset('assets/icons/${m.label}.png', width: 32),
            title: Text(m == null ? 'Press Next to start.' : '${m.san}: ${labels[m.label]!.$1}'),
            subtitle: m == null ? null : Text(labels[m.label]!.$2),
            trailing: m == null ? null : Text(m.eval),
          ),
        ),
        LinearProgressIndicator(
          value: (m?.whiteWin ?? 50) / 100,
          minHeight: 8,
          color: Colors.white,
          backgroundColor: Colors.black,
        ),
        Board(
          fen: shown?.$3.fen ?? m?.fen ?? widget.report.first.before,
          marks: squares != null ? [squares.$1, squares.$2] : m == null ? const [] : [m.from, m.to],
          badge: line == null ? m?.label : null,
        ),
        if (line != null)
          Material(
            color: const Color(0xDD2B180C),
            child: Row(children: [
              IconButton(
                  onPressed: _step > 1 ? () => setState(() => _step--) : null, icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text('Alternative: ${shown!.$2}  ($_step/${line.length})', textAlign: TextAlign.center)),
              IconButton(
                  onPressed: _step < line.length ? () => setState(() => _step++) : null,
                  icon: const Icon(Icons.chevron_right)),
              TextButton(onPressed: () => setState(() => _alt = null), child: const Text('Back to game')),
            ]),
          ),
        Material(color: const Color(0xDD2B180C), child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (var i = 0; i < widget.report.length; i++)
              TextButton(
                style: _ply == i + 1 ? TextButton.styleFrom(backgroundColor: Colors.white12) : null,
                onPressed: () => _go(i + 1),
                child: Text('${i.isEven ? '${i ~/ 2 + 1}. ' : ''}${widget.report[i].san}'),
              ),
          ]),
        )),
        if (m != null)
          Material(
            color: const Color(0xDD2B180C),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text('Alternative moves instead of ${m.san} (tap to play)')),
              for (var i = 0; i < m.alts.length; i++) _alternative(m, before!, i),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _go(_ply - 1), child: const Text('Previous'))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton(onPressed: () => _go(_ply + 1), child: const Text('Next'))),
          ]),
        ),
      ]),
    );
  }
}
