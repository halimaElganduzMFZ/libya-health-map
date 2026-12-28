import 'dart:math' as math;

import 'package:flutter/material.dart';

const brandInk = Color(0xFF182D50);
const brandBlue = Color(0xFF5279CF);
const brandMint = Color(0xFF9EDBCB);

/// The app's medical symbol, using the same crescent as the main brand.
class MedicalCrescentIcon extends StatelessWidget {
  const MedicalCrescentIcon({super.key, this.size, this.color});
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final extent = size ?? theme.size ?? 24;
    return Semantics(
      label: 'الهلال الطبي',
      image: true,
      child: SizedBox.square(
        dimension: extent,
        child: CustomPaint(
          painter: _MedicalCrescentPainter(color ?? theme.color ?? brandBlue),
        ),
      ),
    );
  }
}

class _MedicalCrescentPainter extends CustomPainter {
  const _MedicalCrescentPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(const Rect.fromLTWH(2, 2, 20, 20)),
        Path()..addOval(const Rect.fromLTWH(8, -1, 19, 19)),
      ),
      Paint()..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MedicalCrescentPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// A medical crescent held within a location pin. No medical cross is used.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 64, this.reversed = false});
  final double size;
  final bool reversed;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'شعار ليبيا هيلث، هلال طبي داخل علامة موقع',
    image: true,
    child: SizedBox(
      width: size,
      height: size * 1.12,
      child: CustomPaint(painter: BrandMarkPainter(reversed: reversed)),
    ),
  );
}

class BrandMarkPainter extends CustomPainter {
  const BrandMarkPainter({this.reversed = false});
  final bool reversed;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 112);
    final ink = reversed ? Colors.white : brandBlue;
    final pin = Path()
      ..moveTo(50, 102)
      ..cubicTo(40, 90, 17, 67, 17, 44)
      ..cubicTo(17, 24, 31, 10, 50, 10)
      ..cubicTo(69, 10, 83, 24, 83, 44)
      ..cubicTo(83, 67, 60, 90, 50, 102)
      ..close();
    canvas.drawPath(
      pin,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(const Rect.fromLTWH(32, 27, 37, 37)),
      Path()..addOval(const Rect.fromLTWH(42, 21, 35, 35)),
    );
    canvas.drawPath(crescent, Paint()..color = ink);
    canvas.drawCircle(
      const Offset(50, 77),
      3.5,
      Paint()..color = reversed ? brandMint : const Color(0xFF70B8A2),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(BrandMarkPainter oldDelegate) =>
      reversed != oldDelegate.reversed;
}

Path launchRoute(Size size) => Path()
  ..moveTo(size.width * .16, size.height * .82)
  ..lineTo(size.width * .35, size.height * .82)
  ..quadraticBezierTo(
    size.width * .41,
    size.height * .82,
    size.width * .41,
    size.height * .76,
  )
  ..lineTo(size.width * .41, size.height * .60)
  ..quadraticBezierTo(
    size.width * .41,
    size.height * .54,
    size.width * .47,
    size.height * .54,
  )
  ..lineTo(size.width * .74, size.height * .54)
  ..quadraticBezierTo(
    size.width * .80,
    size.height * .54,
    size.width * .80,
    size.height * .48,
  )
  ..lineTo(size.width * .80, size.height * .32)
  ..quadraticBezierTo(
    size.width * .80,
    size.height * .26,
    size.width * .74,
    size.height * .26,
  )
  ..lineTo(size.width * .63, size.height * .26);

class BrandRoutePainter extends CustomPainter {
  const BrandRoutePainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * .52, size.height * .5);
    canvas.drawCircle(
      c,
      size.width * .30,
      Paint()..color = const Color(0xFFECF1FD),
    );
    canvas.drawCircle(
      c,
      size.width * .38,
      Paint()
        ..color = const Color(0xFFE5ECF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final path = launchRoute(size);
    final metric = path.computeMetrics().first;
    for (double d = 0; d < metric.length; d += 9) {
      canvas.drawPath(
        metric.extractPath(d, math.min(d + 3, metric.length)),
        Paint()
          ..color = brandBlue.withValues(alpha: .20)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = brandBlue
        ..strokeWidth = 2.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      Offset(size.width * .63, size.height * .26),
      8,
      Paint()..color = brandMint.withValues(alpha: .5),
    );
    canvas.drawCircle(
      Offset(size.width * .63, size.height * .26),
      4,
      Paint()..color = const Color(0xFF60A692),
    );
    canvas.drawCircle(
      Offset(size.width * .16, size.height * .82),
      5,
      Paint()..color = const Color(0xFFE4DDA8),
    );
  }

  @override
  bool shouldRepaint(BrandRoutePainter oldDelegate) =>
      progress != oldDelegate.progress;
}
