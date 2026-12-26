import 'package:flutter/material.dart';
import '../analysis.dart';
import 'review.dart';
import '../theme.dart';

class SummaryScreen extends StatelessWidget {
  const SummaryScreen(this.game, {super.key});
  final GameReport game;
  List<MoveReport> get report => game.moves;

  String _percent(double? v) => v == null ? '-' : v.toStringAsFixed(1);

  String _move(int ply) {
    final m = report[ply - 1];
    return '${m.before.split(' ').last}${m.white ? '.' : '...'} ${m.san}';
  }

  Widget _opening() {
    final match = game.openings, o = match.opening;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(o == null ? 'Unknown opening' : '${o.eco}  ${o.name}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        if (o != null && o.variation.isNotEmpty) Text(o.variation),
        if (match.lastPly > 0) Text('Last known position: ${_move(match.lastPly)}'),
        if (match.deviation != null) Text('Left the book: ${_move(match.deviation!)}'),
        Text('Total moves: ${(report.length + 1) ~/ 2}   •   Game accuracy: ${_percent(game.accuracy.overall)}'),
      ]),
    );
  }

  int _count(bool white, String label) =>
      report.where((m) => m.white == white && m.label == label).length;

  TableRow _row(String name, String white, Widget middle, String black) => TableRow(children: [
        for (final w in [Text(name), Center(child: Text(white)), Center(child: middle), Center(child: Text(black))])
          Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: w),
      ]);

  @override
  Widget build(BuildContext context) => WoodScaffold(
        title: 'Game summary',
        body: ListView(padding: const EdgeInsets.all(16), children: [
          _opening(),
          Panel(child: Table(defaultVerticalAlignment: TableCellVerticalAlignment.middle, children: [
            _row('', 'White', const SizedBox(), 'Black'),
            _row('Accuracy', _percent(game.accuracy.white), const SizedBox(), _percent(game.accuracy.black)),
            for (final e in labels.entries)
              _row(e.value.$1, '${_count(true, e.key)}',
                  Image.asset('assets/icons/${e.key}.png', width: 28), '${_count(false, e.key)}'),
          ])),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReviewScreen(report))),
            child: const Text('Start review'),
          ),
        ]),
      );
}
