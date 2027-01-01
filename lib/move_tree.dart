import 'package:dartchess/dartchess.dart';
import 'analysis.dart';

/// A position in the analysis tree. The first child is the main line.
class MoveNode {
  MoveNode(this.pos, {this.san = '', this.from, this.to, this.parent});
  final Position pos;
  final String san;
  final String? from, to;
  final MoveNode? parent;
  final children = <MoveNode>[];
  /// The child visited most recently, for the Forward button.
  MoveNode? last;
  String? eval;

  /// The child reached by [move], adding a new branch if it is not there yet.
  MoveNode play(NormalMove move) {
    final (next, san) = pos.makeSan(move);
    for (final c in children) {
      if (c.san == san) return c;
    }
    final (from, to) = moveSquares(move, san);
    final node = MoveNode(next, san: san, from: from, to: to, parent: this);
    children.add(node);
    return node;
  }

  /// The move with its number; Black's only needs one when [numberIt].
  String label(bool numberIt) =>
      numberIt || parent!.pos.turn == Side.white ? numbered(parent!.pos, [san]) : san;

  /// PGN movetext of everything after this node, variations included.
  String movetext([bool numberIt = true]) {
    if (children.isEmpty) return '';
    final main = children.first;
    return [
      main.label(numberIt),
      for (final v in children.skip(1))
        '(${[v.label(true), v.movetext(false)].where((s) => s.isNotEmpty).join(' ')})',
      main.movetext(children.length > 1),
    ].where((s) => s.isNotEmpty).join(' ');
  }
}
