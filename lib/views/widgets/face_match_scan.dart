import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tetche/core/app_theme.dart';

class FaceMatchScan extends StatefulWidget {
  const FaceMatchScan({super.key});

  @override
  State<FaceMatchScan> createState() => _FaceMatchScanState();
}

class _FaceMatchScanState extends State<FaceMatchScan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn
        ..stop()
        ..value = 0;
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: SizedBox.square(
      dimension: 214,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.ink.withValues(alpha: .82),
          shape: BoxShape.circle,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(132),
                painter: _FaceScanPainter(_turn),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Matching face…',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FaceScanPainter extends CustomPainter {
  _FaceScanPainter(this.turn) : super(repaint: turn);

  final Animation<double> turn;

  // Face landmarks are normalized coordinates for a generic illustration.
  static const _landmarks = <(double, double)>[
    (-.50, -.31),
    (-.40, -.36),
    (-.29, -.37),
    (-.19, -.33),
    (.19, -.33),
    (.29, -.37),
    (.40, -.36),
    (.50, -.31),
    (-.47, -.19),
    (-.35, -.22),
    (-.24, -.19),
    (-.35, -.15),
    (.24, -.19),
    (.35, -.22),
    (.47, -.19),
    (.35, -.15),
    (0, -.12),
    (0, .00),
    (-.10, .16),
    (0, .19),
    (.10, .16),
    (-.24, .38),
    (-.12, .34),
    (0, .37),
    (.12, .34),
    (.24, .38),
    (-.12, .44),
    (0, .47),
    (.12, .44),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final phase = turn.value * 2 * math.pi;
    final sine = math.sin(phase);
    final cosine = math.cos(phase);
    final scale = size.shortestSide * .39;
    final scanY = math.sin(phase) * .98;
    final dot = Paint();

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);

    final frame = Paint()
      ..color = AppColors.white.withValues(alpha: .55)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final edge = size.shortestSide * .46;
    for (final x in [-edge, edge]) {
      for (final y in [-edge, edge]) {
        canvas.drawLine(Offset(x, y), Offset(x * .79, y), frame);
        canvas.drawLine(Offset(x, y), Offset(x, y * .79), frame);
      }
    }

    final sweep = Rect.fromCenter(
      center: Offset(0, scanY * scale),
      width: edge * 1.8,
      height: 12,
    );
    final sweepPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00FFD93D), Color(0x66FFD93D), Color(0x00FFD93D)],
      ).createShader(sweep);
    canvas.drawRect(sweep, sweepPaint);

    void drawDot(double x, double y, double z, {bool landmark = false}) {
      final depth = z * cosine - x * sine;
      if (landmark && depth < .04) return;
      final horizontal = x * cosine + z * sine;
      final perspective = 1 + depth * .12;
      final lit = (y - scanY).abs() < .14;
      dot.color = (lit ? AppColors.yellow : AppColors.white).withValues(
        alpha: landmark
            ? .97
            : depth > 0
            ? .72
            : .25,
      );
      canvas.drawCircle(
        Offset(horizontal * scale * perspective, y * scale * perspective),
        (landmark ? 1.65 : 1.15) * perspective,
        dot,
      );
    }

    for (var row = -6; row <= 6; row++) {
      final y = row / 7;
      final curve = math.sqrt(1 - y * y);
      final halfWidth = curve * (.73 - math.max(0, y) * .21);
      for (var point = 0; point < 22; point++) {
        final angle = (point + (row.isEven ? 0 : .5)) * 2 * math.pi / 22;
        drawDot(halfWidth * math.sin(angle), y, curve * .50 * math.cos(angle));
      }
    }
    for (final (x, y) in _landmarks) {
      drawDot(x, y, .53 + (1 - x.abs() / .73) * .07, landmark: true);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FaceScanPainter oldDelegate) =>
      oldDelegate.turn != turn;
}
