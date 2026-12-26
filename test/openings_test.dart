import 'dart:io';
import 'package:chess_analyzer/openings.dart';
import 'package:dartchess/dartchess.dart' hide File;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final book = OpeningBook.parse(File('assets/openings.tsv').readAsStringSync());
  OpeningMatch find(String pgn) {
    var pos = PgnGame.startingPosition(const {});
    final fens = [pos.fen];
    for (final node in PgnGame.parsePgn(pgn).moves.mainline()) {
      pos = pos.play(pos.parseSan(node.san)!);
      fens.add(pos.fen);
    }
    return book.identify(fens);
  }

  void opens(String pgn, String eco, String name) => test(name, () {
        final m = find(pgn);
        expect('${m.opening?.eco} ${m.opening?.name}', '$eco $name');
      });

  opens('1. e4 c5 2. Nf3 d6 3. d4 cxd4 4. Nxd4 Nf6 5. Nc3 a6', 'B90', 'Sicilian Defense');
  opens('1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5', 'C50', 'Italian Game');
  opens('1. e4 e6 2. d4 d5', 'C00', 'French Defense');
  opens('1. d4 d5 2. c4 c6', 'D10', 'Slav Defense');
  test('transposition', () {
    final a = find('1. d4 d5 2. c4 e6 3. Nc3 Nf6'), b = find('1. c4 e6 2. Nc3 d5 3. d4 Nf6');
    expect(a.opening!.name, b.opening!.name);
    expect(a.opening!.variation, b.opening!.variation);
    expect(b.book.last, true);
  });
  test('early deviation keeps the last known opening', () {
    final m = find('1. e4 e5 2. Ke2 Ke7 3. Kd3 Kd6 4. a3 a6');
    expect(m.deviation! <= 5, true);
    expect(m.book.last, false);
    expect(m.lastPly < m.deviation!, true);
  });
  test('start of game only', () => expect(find('1. e4').deviation, isNull));
}
