import 'package:flutter/material.dart';

class BatikKawungPattern extends StatelessWidget {
  final Color color;
  final Widget? child;
  const BatikKawungPattern({super.key, required this.color, this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _KawungPainter(color),
    child: child,
  );
}

class _KawungPainter extends CustomPainter {
  final Color color;
  _KawungPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    final fill = Paint()
      ..color = color.withOpacity(.34)
      ..style = PaintingStyle.fill;
    const gap = 58.0;

    for (double y = -gap; y < size.height + gap; y += gap) {
      final row = (y / gap).floor();
      for (double x = -gap; x < size.width + gap; x += gap) {
        final cx = x + ((row.isOdd) ? gap / 2 : 0);
        canvas.save();
        canvas.translate(cx, y);
        for (var i = 0; i < 4; i++) {
          canvas.save();
          canvas.rotate(i * 1.57079632679);
          canvas.drawOval(const Rect.fromLTRB(-5, -23, 5, -4), stroke);
          canvas.drawOval(const Rect.fromLTRB(-2.5, -20, 2.5, -7), fill);
          canvas.restore();
        }
        canvas.drawCircle(Offset.zero, 2.3, fill);
        canvas.drawCircle(Offset.zero, 3.7, stroke);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KawungPainter oldDelegate) =>
      oldDelegate.color != color;
}
