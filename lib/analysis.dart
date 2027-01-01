import 'dart:math';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'accuracy.dart';
import 'brilliant.dart';
import 'openings.dart';
import 'engine.dart';

const labels = {
  'brilliant': ('Brilliant', 'A brilliant sacrifice!'),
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

Future<OpeningBook>? _openings;

class GameReport {
  GameReport(this.moves, this.accuracy, this.openings);
  final List<MoveReport> moves;
  final Accuracy accuracy;
  final OpeningMatch openings;
}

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

/// An engine line played out from [start]: each move, its SAN and the result.
List<(NormalMove, String, Position)> lineMoves(Position start, List<String> pv, [int count = 10]) {
  var p = start;
  final out = <(NormalMove, String, Position)>[];
  for (final uci in pv.take(count)) {
    final parsed = Move.parse(uci);
    if (parsed is! NormalMove) break;
    final move = p.normalizeMove(parsed) as NormalMove;
    if (!p.isLegal(move)) break;
    final (next, san) = p.makeSan(move);
    out.add((move, san, next));
    p = next;
  }
  return out;
}

String pvText(Position start, List<String> pv, [int count = 10]) =>
    numbered(start, [for (final (_, san, _) in lineMoves(start, pv, count)) san]);

/// From and to squares to highlight. Castling marks where the king lands.
(String, String) moveSquares(NormalMove move, String san) {
  final rank = move.from.name[1];
  final to = san.startsWith('O-O-O') ? 'c$rank' : san.startsWith('O-O') ? 'g$rank' : move.to.name;
  return (move.from.name, to);
}

/// The mover's win percentage for an engine line.
double lineWin(Line l) =>
    l.mate != null ? (l.mate! > 0 ? 100 : 0) : 100 / (1 + exp(-0.00368208 * (l.cp ?? 0)));

class MoveReport {
  MoveReport(this.san, this.from, this.to, this.white, this.before, this.fen,
      this.label, this.eval, this.accuracy, this.whiteWin, this.alts);
  /// The engine's top lines in the position before the move.
  final List<Line> alts;
  final String san, from, to, before, fen, label, eval;
  final bool white;
  final double accuracy, whiteWin;
}

Future<GameReport> analyze(String pgn, int depth, void Function(double) onProgress) async {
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

  final openings = await (_openings ??= rootBundle.loadString('assets/openings.tsv').then(OpeningBook.parse));
  final found0 = openings.identify([for (final p in positions) p.fen]);
  final standard = positions.first.fen == Chess.initial.fen;
  final cps = <int>[];
  await Engine.instance.init();
  final win = <double>[];
  final best = <String>[];
  final text = <String>[];
  final alts = <List<Line>>[];
  for (var i = 0; i < positions.length; i++) {
    final p = positions[i];
    // Between two book moves a quick search is enough: it only shapes the windows.
    final quiet = (i == 0 || found0.book[i - 1]) && (i == moves.length || found0.book[i]);
    var found = <Line>[];
    if (p.isCheckmate) {
      win.add(0);
      cps.add(AccuracyCalculator.mateCp(p.turn == Side.white ? -1 : 1));
      best.add('');
      text.add('#');
    } else if (p.isStalemate || p.isInsufficientMaterial) {
      win.add(50);
      cps.add(0);
      best.add('');
      text.add('0.00');
    } else {
      final e = await Engine.instance.evaluate(p.fen, quiet ? 10 : depth, multiPv: 3);
      found = e.lines;
      final sign = p.turn == Side.white ? 1 : -1;
      win.add(e.mate != null
          ? (e.mate! > 0 ? 100 : 0)
          : 100 / (1 + exp(-0.00368208 * (e.cp ?? 0))));
      best.add(e.best);
      cps.add(e.mate != null ? AccuracyCalculator.mateCp(sign * e.mate!) : sign * (e.cp ?? 0));
      text.add(e.mate != null ? 'M${e.mate!.abs()}' : (sign * (e.cp ?? 0) / 100).toStringAsFixed(2));
    }
    alts.add(found);
    onProgress(win.length / positions.length);
  }

  if (standard) cps[0] = AccuracyCalculator.initialCp;
  final accuracy = AccuracyCalculator.calculate(cps,
      whiteStarts: positions.first.turn == Side.white,
      excluded: {for (var i = 0; i < moves.length; i++) if (found0.book[i]) i});

  final reports = List.generate(moves.length, (i) {
    final move = moves[i];
    final san = sans[i];
    final white = positions[i].turn == Side.white;
    final after = 100 - win[i + 1];
    final drop = max(0.0, win[i] - after);
    final prevDrop = i > 0 ? max(0.0, win[i - 1] - (100 - win[i])) : 0.0;
    final engineMove = Move.parse(best[i]);
    final isBest = engineMove is NormalMove && positions[i].normalizeMove(engineMove) == move;
    double? bestOther;
    for (final l in alts[i]) {
      final first = lineMoves(positions[i], l.pv, 1);
      if (first.isNotEmpty && first.first.$1 != positions[i].normalizeMove(move)) {
        bestOther = lineWin(l);
        break;
      }
    }
    final brilliant = !found0.book[i] &&
        soundBrilliancy(isBest: isBest, before: win[i], after: after, bestOther: bestOther) &&
        isSacrifice(positions[i], positions[i].normalizeMove(move) as NormalMove,
            earlierFrom: i >= 2 ? positions[i - 2] : null,
            earlierMove: i >= 2 ? positions[i - 2].normalizeMove(moves[i - 2]) as NormalMove : null);
    final label = found0.book[i]
        ? 'book'
        : brilliant
            ? 'brilliant'
            : isBest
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
    final (from, to) = moveSquares(move, san);
    return MoveReport(san, from, to, white, positions[i].fen, positions[i + 1].fen,
        label, text[i + 1], accuracy.moves[i], white ? after : 100 - after, alts[i]);
  });
  return GameReport(reports, accuracy, found0);
}
