import 'package:flutter/material.dart';

class Board extends StatelessWidget {
  const Board({super.key, required this.fen, required this.marks, this.badge, this.dots = const [], this.onTap, this.flipped = false, this.arrows = const []});
  final List<(String, String, Color)> arrows;
  final bool flipped;
  final List<String> dots;
  final void Function(String square)? onTap;
  final String fen;
  final List<String> marks;
  final String? badge;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final s = box.maxWidth / 8;
        final cells = fen.split(' ').first.replaceAll('/', '').split('').expand((c) {
          final n = int.tryParse(c);
          return n == null ? [c] : List.filled(n, '');
        }).toList();
        double left(String sq) => (flipped ? 104 - sq.codeUnitAt(0) : sq.codeUnitAt(0) - 97) * s;
        double top(String sq) => (flipped ? int.parse(sq[1]) - 1 : 8 - int.parse(sq[1])) * s;
        return GestureDetector(
          onTapUp: onTap == null
              ? null
              : (d) {
                  var f = (d.localPosition.dx ~/ s).clamp(0, 7);
                  var r = 8 - (d.localPosition.dy ~/ s).clamp(0, 7);
                  if (flipped) {
                    f = 7 - f;
                    r = 9 - r;
                  }
                  onTap!('${String.fromCharCode(97 + f)}$r');
                },
          child: SizedBox.square(
          dimension: box.maxWidth,
          child: Stack(clipBehavior: Clip.none, children: [
            Image.asset('assets/board.png', width: box.maxWidth),
            for (final sq in marks)
              Positioned(left: left(sq), top: top(sq), width: s, height: s, child: const ColoredBox(color: Color(0x66F6F669))),
            for (var i = 0; i < cells.length; i++)
              if (cells[i].isNotEmpty)
                Positioned(
                  left: (flipped ? 7 - i % 8 : i % 8) * s,
                  top: (flipped ? 7 - i ~/ 8 : i ~/ 8) * s,
                  width: s,
                  height: s,
                  child: Image.asset(
                      'assets/pieces/${cells[i] == cells[i].toUpperCase() ? 'w' : 'b'}${cells[i].toLowerCase()}.png'),
                ),
            for (final sq in dots)
              Positioned(
                left: left(sq) + s * .34,
                top: top(sq) + s * .34,
                width: s * .32,
                height: s * .32,
                child: const DecoratedBox(
                    decoration: BoxDecoration(color: Color(0x88245B2A), shape: BoxShape.circle)),
              ),
            if (arrows.isNotEmpty)
              IgnorePointer(
                child: CustomPaint(
                  size: Size.square(box.maxWidth),
                  painter: _Arrows([
                    for (final (a, b, c) in arrows)
                      (Offset(left(a) + s / 2, top(a) + s / 2), Offset(left(b) + s / 2, top(b) + s / 2), c)
                  ], s),
                ),
              ),
            if (badge != null && marks.length == 2)
              Positioned(
                left: left(marks[1]) + s * .65,
                top: top(marks[1]) - s * .15,
                width: s * .45,
                child: Image.asset('assets/icons/$badge.png'),
              ),
          ]),
        ));
      });
}

class _Arrows extends CustomPainter {
  _Arrows(this.list, this.s);
  final List<(Offset, Offset, Color)> list;
  final double s;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (a, b, color) in list) {
      final d = (b - a) / (b - a).distance;
      final n = Offset(-d.dy, d.dx) * (s * .25);
      final base = b - d * (s * .4);
      final paint = Paint()
        ..color = color
        ..strokeWidth = s * .18;
      canvas.drawLine(a, base, paint);
      canvas.drawPath(Path()..addPolygon([b, base + n, base - n], true), paint);
    }
  }

  @override
  bool shouldRepaint(_Arrows old) => true;
}
