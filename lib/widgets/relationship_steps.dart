import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'soft/soft_motion.dart';
import 'soft/soft_shapes.dart';

/// 통화 → 사진 공개 → 데이트 중 어디까지 왔는지. 단계가 오르면 길이 이어서 칠해진다.
class RelationshipSteps extends StatelessWidget {
  const RelationshipSteps({super.key, required this.step});

  static const names = ['통화', '사진 공개', '데이트'];

  /// 지금 단계 (1~3)
  final int step;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      label: '${names.length}단계 중 $step단계, ${names[step - 1]}',
      excludeSemantics: true,
      child: Column(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(
              begin: still ? step.toDouble() : 1,
              end: step.toDouble(),
            ),
            duration: Duration(milliseconds: still ? 0 : 1100),
            curve: Curves.easeInOutCubic,
            builder:
                (_, progress, _) => SoftCanvas(
                  size: const Size(double.infinity, 58),
                  onPaint:
                      (canvas, size, t) =>
                          _paint(canvas, size, t, progress, step),
                ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, name) in names.indexed)
                Expanded(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      fontWeight:
                          index == step - 1 ? FontWeight.w700 : FontWeight.w400,
                      color: index < step ? AppColors.deepPurple : AppColors.sub,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static void _paint(
    Canvas canvas,
    Size size,
    double t,
    double progress,
    int step,
  ) {
    final w = size.width;
    // 글자 칸의 가운데와 맞춘다
    final from = w / 6;
    final to = w * 5 / 6;
    double road(double x) =>
        30 + 5.5 * math.sin((x - from) / (to - from) * math.pi * 3 + t * 1.1);
    void line(double end, Color color) {
      final path = Path()..moveTo(from, road(from));
      for (var x = from; x < end; x += 4) {
        path.lineTo(x, road(x));
      }
      canvas.drawPath(
        path..lineTo(end, road(end)),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    line(to, AppColors.lilac);
    if (progress > 1.01) {
      line(from + (to - from) * (progress - 1) / 2, AppColors.primary);
    }
    for (var i = 0; i < names.length; i++) {
      final x = from + (to - from) * i / 2;
      final center = Offset(x, road(x));
      final reached = progress >= i + 0.94;
      final current = i == step - 1 && reached;
      final pulse = math.sin(t * 3);
      if (current) {
        canvas.drawPath(
          blobPath(
            center,
            19 + 2 * pulse,
            19 + 2 * pulse,
            t,
            wobble: 0.08,
            seed: i.toDouble(),
          ),
          Paint()..color = AppColors.primary.withValues(alpha: 0.22),
        );
      }
      final radius = reached ? 12.5 + (current ? 1.4 * pulse : 0) : 10.0;
      canvas.drawPath(
        blobPath(center, radius, radius, t, wobble: 0.07, seed: i.toDouble()),
        Paint()..color = reached ? AppColors.primary : AppColors.lilac,
      );
      if (reached) {
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - 5, center.dy)
            ..lineTo(center.dx - 1.4, center.dy + 3.8)
            ..lineTo(center.dx + 5, center.dy - 3.6),
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      } else {
        canvas.drawCircle(center, 4, Paint()..color = Colors.white);
      }
    }
  }
}
