import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// 가로 점선. 주어진 폭을 채우고 높이 가운데에 그린다.
class DottedLine extends StatelessWidget {
  const DottedLine({super.key, this.color = const Color(0xB37A35B5)});

  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 4),
    painter: _DottedLinePainter(color),
  );
}

class _DottedLinePainter extends CustomPainter {
  const _DottedLinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintDots(canvas, 0, size.width, size.height / 2, color);

  @override
  bool shouldRepaint(_DottedLinePainter old) => old.color != color;
}

/// [y] 높이에 [from]부터 [to]까지 점을 찍는다.
void paintDots(
  Canvas canvas,
  double from,
  double to,
  double y, [
  Color? color,
]) {
  final paint =
      Paint()..color = color ?? AppColors.primary.withValues(alpha: 0.7);
  for (var x = from + 2; x <= to - 1; x += 8) {
    canvas.drawCircle(Offset(x, y), 1.6, paint);
  }
}
