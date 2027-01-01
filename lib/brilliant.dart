/// Brilliant move detection: a sound, voluntary piece sacrifice.
library;

import 'dart:math';
import 'package:dartchess/dartchess.dart';

const _value = {Role.pawn: 1, Role.knight: 3, Role.bishop: 3, Role.rook: 5, Role.queen: 9, Role.king: 0};

/// Material [move] wins at once, in pawns.
int _taken(Position pos, NormalMove move) {
  final mover = pos.board.pieceAt(move.from)!;
  final target = pos.board.pieceAt(move.to);
  var v = 0;
  if (target != null) {
    // Castling is written as the king taking its own rook.
    if (target.color != mover.color) v = _value[target.role]!;
  } else if (mover.role == Role.pawn && move.from.file != move.to.file) {
    v = 1; // en passant
  }
  if (move.promotion != null) v += _value[move.promotion]! - 1;
  return v;
}

/// Legal captures, biggest prize first, then the cheapest attacker.
List<(NormalMove, int)> _captures(Position pos) {
  final out = <(NormalMove, int, int)>[];
  for (final entry in pos.legalMoves.entries) {
    final role = pos.board.pieceAt(entry.key)!.role;
    for (final to in entry.value.squares) {
      final promotes = role == Role.pawn && (to.rank == Rank.first || to.rank == Rank.eighth);
      final move = NormalMove(from: entry.key, to: to, promotion: promotes ? Role.queen : null);
      final v = _taken(pos, move);
      if (v > 0) out.add((move, v, role == Role.king ? 10 : _value[role]!));
    }
  }
  out.sort((a, b) => a.$2 != b.$2 ? b.$2 - a.$2 : a.$3 - b.$3);
  return [for (final (move, v, _) in out) (move, v)];
}

/// Material the side to move can still win by captures alone (alpha-beta).
int _gain(Position pos, int alpha, int beta) {
  var best = 0;
  for (final (move, v) in _captures(pos)) {
    final floor = max(best, alpha);
    if (best >= beta || v <= floor) break;
    best = max(best, v - _gain(pos.playUnchecked(move), v - beta, v - floor));
  }
  return best;
}

/// Squares of pieces (not pawns) that the side to move in [pos] can win,
/// by at least one pawn more than the [taken] material paid for them.
Set<Square> _offered(Position pos, int taken) {
  final out = <Square>{};
  for (final (move, v) in _captures(pos)) {
    final target = pos.board.pieceAt(move.to);
    if (target == null || target.role == Role.pawn || v - taken < 1) continue;
    if (v - _gain(pos.playUnchecked(move), -100, 100) - taken >= 1) out.add(move.to);
  }
  return out;
}

/// Whether [move] gives up material on purpose.
///
/// [earlier] is the position right after the mover's previous move and
/// [earlierMove] that move from [earlierFrom]: a piece that was already on
/// offer there is not sacrificed a second time.
bool isSacrifice(Position before, NormalMove move,
    {Position? earlierFrom, NormalMove? earlierMove}) {
  final after = before.playUnchecked(move);
  var offered = _offered(after, _taken(before, move));
  if (offered.isEmpty) return false;
  if (earlierFrom != null && earlierMove != null) {
    final earlier = earlierFrom.playUnchecked(earlierMove);
    final old = _offered(earlier, _taken(earlierFrom, earlierMove));
    offered = {
      for (final sq in offered)
        if (!old.contains(sq) || earlier.board.pieceAt(sq) != after.board.pieceAt(sq)) sq
    };
    if (offered.isEmpty) return false;
  }
  // Voluntary: some other move would have kept everything.
  for (final entry in before.legalMoves.entries) {
    for (final to in entry.value.squares) {
      final role = before.board.pieceAt(entry.key)!.role;
      final promotes = role == Role.pawn && (to.rank == Rank.first || to.rank == Rank.eighth);
      final other = NormalMove(from: entry.key, to: to, promotion: promotes ? Role.queen : null);
      if (_offered(before.playUnchecked(other), _taken(before, other)).isEmpty) return true;
    }
  }
  return false;
}

/// The engine's side of the rule. All values are win percentages of the mover.
///
/// The move must be (nearly) the best, must not leave the mover worse, and the
/// best other move must not already be completely winning.
bool soundBrilliancy({
  required bool isBest,
  required double before,
  required double after,
  required double? bestOther,
}) =>
    (isBest || before - after <= 2) && after >= 45 && bestOther != null && bestOther < 95;
