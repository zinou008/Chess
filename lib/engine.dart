import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:stockfish/stockfish.dart';

class Line {
  Line(this.cp, this.mate, this.pv);
  final int? cp, mate;
  final List<String> pv;
}

class Eval {
  Eval(this.lines, this.best);
  final List<Line> lines;
  final String best;
  int? get cp => lines.isEmpty ? null : lines.first.cp;
  int? get mate => lines.isEmpty ? null : lines.first.mate;
}

/// One engine for the whole app: the plugin allows a single instance.
class Engine {
  Engine._();
  static final instance = Engine._();
  late final Stockfish _sf = Stockfish();
  bool cancelled = false;

  Future<void> init() async {
    cancelled = false;
    while (_sf.state.value == StockfishState.starting) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    if (_sf.state.value != StockfishState.ready) throw Exception('Could not start the engine');
    await _send('isready', 'readyok');
  }

  Future<void> _send(String cmd, String until, [void Function(String)? onLine]) async {
    final done = Completer<void>();
    final sub = _sf.stdout.listen((line) {
      onLine?.call(line);
      if (line.startsWith(until) && !done.isCompleted) done.complete();
    });
    _sf.stdin = cmd;
    try {
      await done.future;
    } finally {
      await sub.cancel();
    }
  }

  Future<void> _queue = Future.value();

  /// Scores are from the side to move. Searches run one at a time.
  Future<Eval> evaluate(String fen, int depth,
      {int multiPv = 1, bool Function()? stale, void Function(List<Line>, int)? onUpdate}) {
    final result = _queue.then((_) async {
      if (cancelled) throw Exception('Analysis cancelled');
      if (stale?.call() ?? false) return Eval([], '');
      final found = <int, Line>{};
      var best = '';
      _sf.stdin = 'setoption name Threads value ${max(1, min(4, Platform.numberOfProcessors ~/ 2))}';
      _sf.stdin = 'setoption name Hash value 128';
      _sf.stdin = 'setoption name MultiPV value $multiPv';
      _sf.stdin = 'position fen $fen';
      await _send('go depth $depth', 'bestmove', (l) {
        if (l.startsWith('bestmove')) best = l.split(' ')[1];
        final m = RegExp(r' depth (\d+) .*?multipv (\d+) .*?score (cp|mate) (-?\d+).*? pv (.+)').firstMatch(l);
        if (m == null || l.contains('bound')) return;
        final v = int.parse(m[4]!);
        found[int.parse(m[2]!)] = Line(m[3] == 'cp' ? v : null, m[3] == 'mate' ? v : null, m[5]!.split(' '));
        onUpdate?.call([for (final k in found.keys.toList()..sort()) found[k]!], int.parse(m[1]!));
      });
      if (cancelled) throw Exception('Analysis cancelled');
      return Eval([for (final k in found.keys.toList()..sort()) found[k]!], best);
    });
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  void stop() {
    if (_sf.state.value == StockfishState.ready) _sf.stdin = 'stop';
  }

  void cancel() {
    cancelled = true;
    if (_sf.state.value == StockfishState.ready) _sf.stdin = 'stop';
  }
}
