import 'package:flutter/material.dart';

class CartoonPortrait extends CustomPainter {
  const CartoonPortrait(this.variant);

  final int variant;

  static const _palettes = [
    (
      Color(0xFFFFE38A),
      Color(0xFFA85E42),
      Color(0xFF271C29),
      Color(0xFF4257CB),
    ),
    (
      Color(0xFFE3D8F9),
      Color(0xFFEDB289),
      Color(0xFF592F39),
      Color(0xFF167F7E),
    ),
    (
      Color(0xFFBBE7FC),
      Color(0xFFD99367),
      Color(0xFF38252F),
      Color(0xFFBD466C),
    ),
    (
      Color(0xFFFFD4BA),
      Color(0xFF8E5140),
      Color(0xFF302637),
      Color(0xFF4C793F),
    ),
    (
      Color(0xFFC6EBDD),
      Color(0xFFF2BD94),
      Color(0xFF4C302A),
      Color(0xFF6964B9),
    ),
    (
      Color(0xFFC9D7FF),
      Color(0xFFC58259),
      Color(0xFF232533),
      Color(0xFFC84D36),
    ),
    (
      Color(0xFFFFD7E9),
      Color(0xFFDFA180),
      Color(0xFF57405A),
      Color(0xFF396CC2),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final paletteIndex = variant.clamp(0, _palettes.length - 1).toInt();
    final (background, skin, hair, shirt) = _palettes[paletteIndex];
    final ink = const Color(0xFF30243A);
    final shade = Color.lerp(skin, hair, .22)!;
    final paint = Paint();

    void oval(double x, double y, double w, double h, Color color) {
      canvas.drawOval(Rect.fromLTWH(x, y, w, h), paint..color = color);
    }

    void fill(Path path, Color color) {
      canvas.drawPath(path, paint..color = color);
    }

    void stroke(Path path, Color color, double width) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 100, 100),
      paint..color = background,
    );
    oval(10, 12, 80, 80, const Color(0x33FFFFFF));
    if (variant == 1 || variant == 6) oval(44, 5, 25, 25, hair);
    if (variant == 0 || variant == 2 || variant == 3) {
      oval(21, 19, 58, 68, hair);
    } else {
      oval(25, 17, 50, 44, hair);
    }
    fill(
      Path()
        ..moveTo(8, 100)
        ..quadraticBezierTo(12, 82, 27, 76)
        ..quadraticBezierTo(50, 66, 73, 76)
        ..quadraticBezierTo(88, 82, 92, 100)
        ..close(),
      shirt,
    );
    oval(39, 65, 22, 17, shade);
    oval(42, 61, 16, 19, skin);
    oval(24, 44, 13, 16, shade);
    oval(63, 44, 13, 16, shade);
    fill(
      Path()
        ..moveTo(29, 38)
        ..quadraticBezierTo(50, 19, 71, 38)
        ..lineTo(69, 54)
        ..cubicTo(67, 66, 58, 74, 50, 74)
        ..cubicTo(42, 74, 33, 66, 31, 54)
        ..close(),
      skin,
    );

    final fringe = Path()..moveTo(27, 45);
    switch (variant) {
      case 1 || 3 || 6:
        fringe
          ..cubicTo(19, 20, 43, 11, 61, 17)
          ..quadraticBezierTo(78, 21, 73, 46)
          ..quadraticBezierTo(61, 43, 57, 29)
          ..quadraticBezierTo(46, 40, 33, 35);
      default:
        fringe
          ..cubicTo(21, 31, 24, 17, 40, 16)
          ..quadraticBezierTo(51, 6, 71, 17)
          ..quadraticBezierTo(80, 28, 72, 45)
          ..lineTo(66, 32)
          ..quadraticBezierTo(47, 39, 35, 29);
    }
    fill(fringe..close(), hair);

    for (final x in [40.0, 60.0]) {
      stroke(
        Path()
          ..moveTo(x - 3, 43)
          ..quadraticBezierTo(x, 41, x + 3, 43),
        hair,
        1.7,
      );
      oval(x - 2.3, 46, 4.6, 6, ink);
      oval(x - 1.1, 46.8, 1.5, 1.6, Colors.white);
    }
    oval(34, 54, 8, 4, const Color(0x44F36680));
    oval(58, 54, 8, 4, const Color(0x44F36680));
    stroke(
      Path()
        ..moveTo(50, 50)
        ..lineTo(48.6, 55)
        ..lineTo(51, 55),
      shade,
      1.5,
    );
    fill(
      Path()
        ..moveTo(43, 59)
        ..quadraticBezierTo(50, 62, 57, 59)
        ..quadraticBezierTo(50, 72, 43, 59)
        ..close(),
      ink,
    );
    stroke(
      Path()
        ..moveTo(46, 61)
        ..quadraticBezierTo(50, 63, 54, 61),
      Colors.white,
      1.4,
    );

    if (variant == 1 || variant == 4) {
      final frames = Path()
        ..addOval(const Rect.fromLTWH(32, 43, 15, 14))
        ..addOval(const Rect.fromLTWH(53, 43, 15, 14))
        ..moveTo(47, 49)
        ..quadraticBezierTo(50, 46, 53, 49);
      stroke(frames, ink, 2);
    }
    if (variant == 0 || variant == 3) {
      oval(27, 57, 4, 5, const Color(0xFFFFD93D));
      oval(69, 57, 4, 5, const Color(0xFFFFD93D));
    }
    stroke(
      Path()
        ..moveTo(37, 77)
        ..quadraticBezierTo(50, 92, 63, 77),
      Colors.white.withValues(alpha: .55),
      2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CartoonPortrait oldDelegate) =>
      variant != oldDelegate.variant;
}
