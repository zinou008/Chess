/// Offline opening book built from lichess-org/chess-openings (CC0).
class Opening {
  Opening(this.eco, this.name, this.variation, this.pgn);
  final String eco, name, variation, pgn;
}

class OpeningMatch {
  OpeningMatch(this.book, this.opening, this.lastPly, this.deviation);
  /// book[i]: the position after ply i + 1 is known theory.
  final List<bool> book;
  final Opening? opening;
  /// Ply of the last named position, and of the first move out of book.
  final int lastPly;
  final int? deviation;
}

class OpeningBook {
  OpeningBook.parse(String tsv) {
    for (final line in tsv.split('\n')) {
      if (line.isEmpty) continue;
      final f = line.split('\t');
      _positions[f[0]] = f.length < 5 ? null : Opening(f[1], f[2], f[3], f[4]);
    }
  }
  final _positions = <String, Opening?>{};

  /// Placement, turn and castling: the same position by any move order.
  static String key(String fen) => fen.split(' ').take(3).join(' ');

  /// [fens] holds the start position followed by the position after each ply.
  OpeningMatch identify(List<String> fens) {
    final book = <bool>[];
    Opening? opening;
    var lastPly = 0;
    for (var i = 1; i < fens.length; i++) {
      final k = key(fens[i]);
      book.add(_positions.containsKey(k));
      if (_positions[k] != null) {
        opening = _positions[k];
        lastPly = i;
      }
    }
    final out = book.indexOf(false);
    return OpeningMatch(book, opening, lastPly, out < 0 ? null : out + 1);
  }
}
