import 'dart:math';
import 'package:dartchess/dartchess.dart';
import 'engine.dart';

const labels = {
  'brilliant': ('Brilliant', 'A brilliant move!'),
  'great': ('Great', 'A great find.'),
  'best': ('Best', 'The engine agrees.'),
  'excellent': ('Excellent', 'Very strong.'),
  'good': ('Good', 'A solid move.'),
  'book': ('Book', 'Known opening theory.'),
  'inaccuracy': ('Inaccuracy', 'There was something better.'),
  'mistake': ('Mistake', 'This gives ground away.'),
  'miss': ('Miss', 'You missed a chance to punish.'),
  'blunder': ('Blunder', 'This loses a lot.'),
};

const _book = [
  'e4 e5 Nf3 Nc6 Bb5 a6 ', 'e4 e5 Nf3 Nc6 Bc4 Bc5 ', 'e4 e5 Nf3 d6 d4 ',
  'e4 c5 Nf3 d6 d4 ', 'e4 e6 d4 d5 ', 'e4 c6 d4 d5 ',
  'd4 d5 c4 e6 ', 'd4 d5 c4 c6 ', 'd4 Nf6 c4 g6 ',
];

String numbered(Position start, Iterable<String> sans) {
  var ply = (start.fullmoves - 1) * 2 + (start.turn == Side.white ? 0 : 1);
  final out = <String>[];
  for (final san in sans) {
    if (ply.isEven) {
      out.add('${ply ~/ 2 + 1}.');
    } else if (out.isEmpty) {
      out.add('${ply ~/ 2 + 1}...');
    }
    out.add(san);
    ply++;
  }
  return out.join(' ');
}

/// White's point of view.
String scoreText(Line l, Side turn) {
  final s = turn == Side.white ? 1 : -1;
  if (l.mate != null) return '${l.mate! * s < 0 ? '-' : ''}M${l.mate!.abs()}';
  final v = s * (l.cp ?? 0) / 100;
  return '${v > 0 ? '+' : ''}${v.toStringAsFixed(2)}';
}

String pvText(Position start, List<String> pv, [int count = 10]) {
  var p = start;
  final sans = <String>[];
  for (final uci in pv.take(count)) {
    final parsed = Move.parse(uci);
    if (parsed == null) break;
    final move = p.normalizeMove(parsed);
    if (!p.isLegal(move)) break;
    final (next, san) = p.makeSan(move);
    sans.add(san);
    p = next;
  }
  return numbered(start, sans);
}

class MoveReport {
  MoveReport(this.san, this.from, this.to, this.white, this.before, this.fen,
      this.label, this.eval, this.accuracy, this.whiteWin, this.alts);
  final List<String> alts;
  final String san, from, to, before, fen, label, eval;
  final bool white;
  final double accuracy, whiteWin;
}

Future<List<MoveReport>> analyze(String pgn, int depth, void Function(double) onProgress) async {
  final game = PgnGame.parsePgn(pgn);
  var pos = PgnGame.startingPosition(game.headers);
  final positions = [pos];
  final moves = <NormalMove>[];
  final sans = <String>[];
  for (final node in game.moves.mainline()) {
    final move = pos.parseSan(node.san);
    if (move is! NormalMove) throw Exception('Illegal move: ${node.san}');
    pos = pos.play(move);
    positions.add(pos);
    moves.add(move);
    sans.add(node.san);
  }
  if (moves.isEmpty) throw Exception('No moves found in the PGN');

  await Engine.instance.init();
  final win = <double>[];
  final best = <String>[];
  final text = <String>[];
  final alts = <List<String>>[];
  for (final p in positions) {
    var found = <String>[];
    if (p.isCheckmate) {
      win.add(0);
      best.add('');
      text.add('#');
    } else if (p.isStalemate || p.isInsufficientMaterial) {
      win.add(50);
      best.add('');
      text.add('0.00');
    } else {
      final e = await Engine.instance.evaluate(p.fen, depth, multiPv: 3);
      found = [for (final l in e.lines) '${scoreText(l, p.turn)}   ${pvText(p, l.pv, 5)}'];
      final sign = p.turn == Side.white ? 1 : -1;
      win.add(e.mate != null
          ? (e.mate! > 0 ? 100 : 0)
          : 100 / (1 + exp(-0.00368208 * (e.cp ?? 0))));
      best.add(e.best);
      text.add(e.mate != null ? 'M${e.mate!.abs()}' : (sign * (e.cp ?? 0) / 100).toStringAsFixed(2));
    }
    alts.add(found);
    onProgress(win.length / positions.length);
  }

  return List.generate(moves.length, (i) {
    final move = moves[i];
    final san = sans[i];
    final white = positions[i].turn == Side.white;
    final after = 100 - win[i + 1];
    final drop = max(0.0, win[i] - after);
    final prevDrop = i > 0 ? max(0.0, win[i - 1] - (100 - win[i])) : 0.0;
    final line = '${sans.take(i + 1).join(' ')} ';
    final engineMove = Move.parse(best[i]);
    final label = _book.any((o) => o.startsWith(line))
        ? 'book'
        : engineMove != null && positions[i].normalizeMove(engineMove) == move
            ? 'best'
            : prevDrop >= 20 && drop >= 10
                ? 'miss'
                : drop >= 30
                    ? 'blunder'
                    : drop >= 20
                        ? 'mistake'
                        : drop >= 10
                            ? 'inaccuracy'
                            : drop >= 3
                                ? 'good'
                                : 'excellent';
    final rank = move.from.name[1];
    final to = san.startsWith('O-O-O') ? 'c$rank' : san.startsWith('O-O') ? 'g$rank' : move.to.name;
    final accuracy = (103.1668 * exp(-0.04354 * drop) - 3.1669).clamp(0.0, 100.0);
    return MoveReport(san, move.from.name, to, white, positions[i].fen, positions[i + 1].fen,
        label, text[i + 1], accuracy, white ? after : 100 - after, alts[i]);
  });
}
