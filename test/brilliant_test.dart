import 'package:chess_analyzer/brilliant.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whether the last move of [sans], played from [fen], is a sacrifice.
bool last(String sans, [String? fen]) {
  Position pos = fen == null ? Chess.initial : Chess.fromSetup(Setup.parseFen(fen));
  final positions = <Position>[pos];
  final moves = <NormalMove>[];
  for (final san in sans.split(' ')) {
    final move = pos.parseSan(san) as NormalMove;
    moves.add(move);
    pos = pos.play(move);
    positions.add(pos);
  }
  final i = moves.length - 1;
  return isSacrifice(positions[i], moves[i],
      earlierFrom: i >= 2 ? positions[i - 2] : null, earlierMove: i >= 2 ? moves[i - 2] : null);
}

void main() {
  test("Legal's mate: Nxe5 leaves the queen", () => expect(last('e4 e5 Nf3 d6 Bc4 Bg4 Nc3 g6 Nxe5'), isTrue));
  test('Opera game: Qb8+', () {
    expect(
        last('e4 e5 Nf3 d6 d4 Bg4 dxe5 Bxf3 Qxf3 dxe5 Bc4 Nf6 Qb3 Qe7 Nc3 c6 Bg5 b5 Nxb5 cxb5 '
            'Bxb5+ Nbd7 O-O-O Rd8 Rxd7 Rxd7 Rd1 Qe6 Bxd7+ Nxd7 Qb8+'),
        isTrue);
  });
  test('a quiet move is not', () => expect(last('e4'), isFalse));
  test('an even trade is not', () => expect(last('e4 e5 Nf3 Nc6 Bb5 a6 Bxc6'), isFalse));
  test('a piece is offered only once', () {
    const fen = '4k3/8/3p4/8/8/5N2/P6P/4K3 w - - 0 1';
    expect(last('Ne5', fen), isTrue);
    expect(last('Ne5 Kd8 a3', fen), isFalse);
  });
  test('the engine must agree', () {
    expect(soundBrilliancy(isBest: true, before: 60, after: 58, bestOther: 50), isTrue);
    expect(soundBrilliancy(isBest: false, before: 60, after: 40, bestOther: 50), isFalse);
    expect(soundBrilliancy(isBest: true, before: 99, after: 99, bestOther: 97), isFalse);
    expect(soundBrilliancy(isBest: true, before: 60, after: 60, bestOther: null), isFalse);
  });
}
