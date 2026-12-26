import 'dart:async';
import 'package:stockfish/stockfish.dart';

class Eval {
  Eval(this.cp, this.mate, this.best);
  final int? cp, mate;
  final String best;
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

  /// Score from the side to move.
  Future<Eval> evaluate(String fen, int depth) async {
    int? cp, mate;
    var best = '';
    _sf.stdin = 'position fen $fen';
    await _send('go depth $depth', 'bestmove', (l) {
      if (l.startsWith('bestmove')) best = l.split(' ')[1];
      final m = RegExp(r'score (cp|mate) (-?\d+)').firstMatch(l);
      if (m != null && !l.contains('bound')) {
        final v = int.parse(m[2]!);
        cp = m[1] == 'cp' ? v : null;
        mate = m[1] == 'mate' ? v : null;
      }
    });
    if (cancelled) throw Exception('Analysis cancelled');
    return Eval(cp, mate, best);
  }

  void cancel() {
    cancelled = true;
    if (_sf.state.value == StockfishState.ready) _sf.stdin = 'stop';
  }
}
