import 'package:flutter/material.dart';
import '../analysis.dart';
import 'review.dart';
import '../theme.dart';

class SummaryScreen extends StatelessWidget {
  const SummaryScreen(this.report, {super.key});
  final List<MoveReport> report;

  String _accuracy(bool white) {
    final side = report.where((m) => m.white == white).toList();
    if (side.isEmpty) return '-';
    return (side.fold(0.0, (s, m) => s + m.accuracy) / side.length).toStringAsFixed(1);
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
          Panel(child: Table(defaultVerticalAlignment: TableCellVerticalAlignment.middle, children: [
            _row('', 'White', const SizedBox(), 'Black'),
            _row('Accuracy', _accuracy(true), const SizedBox(), _accuracy(false)),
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
