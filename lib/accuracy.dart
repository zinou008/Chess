/// Port of Lichess accuracy (https://lichess.org/page/accuracy):
/// AccuracyPercent.scala (lichess-org/lila, AGPL-3.0), WinPercent and
/// Maths (lichess-org/scalachess and scalalib).
library;

import 'dart:math';

class Accuracy {
  Accuracy(this.moves, this.white, this.black, this.overall);
  final List<double> moves;
  /// Null when a side has no counted move.
  final double? white, black, overall;
}

class AccuracyCalculator {
  /// Lichess's evaluation of the standard start position.
  static const initialCp = 15;

  static double winPercent(int cp) =>
      50 + 50 * (2 / (1 + exp(-0.00368208 * cp.clamp(-1000, 1000))) - 1);

  static int mateCp(int whiteMate) => whiteMate > 0 ? 1000 : -1000;

  /// Both values are win percentages of the player who moved.
  static double moveAccuracy(double before, double after) => after >= before
      ? 100
      : (103.1668100711649 * exp(-0.04354415386753951 * (before - after)) - 3.166924740191411 + 1)
          .clamp(0, 100)
          .toDouble();

  /// [cps]: centipawns from White's view for the start and after every ply.
  /// Plies in [excluded] (book moves) still shape the volatility windows but
  /// are left out of the means. Lichess itself excludes none.
  static Accuracy calculate(List<int> cps, {bool whiteStarts = true, Set<int> excluded = const {}}) {
    if (cps.length < 2) return Accuracy([], null, null, null);
    final wins = cps.map(winPercent).toList();
    final size = ((cps.length - 1) ~/ 10).clamp(2, 8);
    final windows = [
      for (var i = 0; i < min(size, wins.length) - 2; i++) wins.sublist(0, size),
      for (var i = 0; i + size <= wins.length; i++) wins.sublist(i, i + size),
    ];
    bool isWhite(int i) => i.isEven == whiteStarts;
    final weights = [for (final w in windows) _deviation(w).clamp(0.5, 12).toDouble()];
    final moves = [
      for (var i = 0; i + 1 < wins.length; i++)
        isWhite(i) ? moveAccuracy(wins[i], wins[i + 1]) : moveAccuracy(wins[i + 1], wins[i])
    ];

    double? mean(bool Function(int) include) {
      var sum = 0.0, weight = 0.0, inverse = 0.0;
      var count = 0;
      for (var i = 0; i < moves.length; i++) {
        if (excluded.contains(i) || !include(i)) continue;
        sum += moves[i] * weights[i];
        weight += weights[i];
        inverse += 1 / max(1, moves[i]);
        count++;
      }
      return count == 0 ? null : (sum / weight + count / inverse) / 2;
    }

    return Accuracy(moves, mean(isWhite), mean((i) => !isWhite(i)), mean((_) => true));
  }

  static double _deviation(List<double> xs) {
    final mean = xs.reduce((a, b) => a + b) / xs.length;
    return sqrt(xs.fold(0.0, (s, x) => s + (x - mean) * (x - mean)) / xs.length);
  }
}
