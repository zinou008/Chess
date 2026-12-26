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
  void _go(int n) => setState(() => _ply = n.clamp(0, widget.report.length));

  @override
  Widget build(BuildContext context) {
    final m = _ply == 0 ? null : widget.report[_ply - 1];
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
          fen: m?.fen ?? widget.report.first.before,
          marks: m == null ? const [] : [m.from, m.to],
          badge: m?.label,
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
              Padding(padding: const EdgeInsets.all(8), child: Text('Engine choices instead of ${m.san}')),
              for (final a in m.alts)
                Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: Text(a)),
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
