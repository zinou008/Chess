// Scenarios and tolerances from lila's AccuracyPercentTest.scala.
import 'package:chess_analyzer/accuracy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Accuracy run(List<int> cps, {bool white = true, Set<int> skip = const {}}) =>
      AccuracyCalculator.calculate([15, ...cps], whiteStarts: white, excluded: skip);
  void check(String name, List<int> cps, double w, double b, [double tolerance = 8]) => test(name, () {
        expect(run(cps).white!, closeTo(w, tolerance));
        expect(run(cps).black!, closeTo(b, tolerance));
      });
  final perfect = List.filled(20, 15);
  List<int> pairs(int cp, int n) => [for (var i = 0; i < n; i++) ...[cp, 15]];

  test('empty game', () => expect(run([]).white, isNull));
  check('two good moves', [15, 15], 100, 100, 1);
  check('white blunders first', [-900, -900], 10, 100, 5);
  check('both blunder', [-900, 0], 10, 10, 5);
  check('20 perfect moves', perfect, 100, 100, 1);
  check('white blunders after 20', [...perfect, -900], 50, 100, 5);
  check('short game, average', pairs(-50, 5), 76, 76);
  check('long game, average', pairs(-50, 50), 76, 76);
  check('long game, poor', pairs(-135, 50), 54, 54);
  test('mate and extremes are capped', () {
    expect(AccuracyCalculator.winPercent(5000), AccuracyCalculator.winPercent(AccuracyCalculator.mateCp(3)));
  });
  test('book moves do not count', () {
    final cps = [-300, 15, 15, 15];
    expect(run(cps, skip: {0, 1}).white!, closeTo(100, 0.01));
    expect(run(cps).white! < 90, true);
    expect(run([15, 15], skip: {0, 1}).white, isNull);
  });
  test('Black moving first', () {
    expect(run([900], white: false).black!, closeTo(10, 5));
  });
}
