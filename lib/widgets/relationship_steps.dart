import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// 통화 → 사진 공개 → 데이트 중 어디까지 왔는지.
///
/// 평소에는 멈춰 있고, 단계가 오를 때만 길이 이어서 칠해진다.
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
            tween: Tween(begin: step.toDouble(), end: step.toDouble()),
            duration: Duration(milliseconds: still ? 0 : 900),
            curve: Curves.easeInOutCubic,
            builder:
                (_, progress, _) => CustomPaint(
                  size: const Size(double.infinity, 40),
                  painter: _StepsPainter(progress, step),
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
}

class _StepsPainter extends CustomPainter {
  const _StepsPainter(this.progress, this.step);

  /// 칠해진 정도. 1이면 첫 단계까지, 3이면 끝까지다.
  final double progress;
  final int step;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    // 글자 칸의 가운데와 맞춘다
    final from = size.width / 6;
    final gap = size.width / 3;
    void line(double end, Color color) => canvas.drawLine(
      Offset(from, y),
      Offset(end, y),
      Paint()
        ..color = color
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    line(from + gap * 2, AppColors.lilac);
    if (progress > 1) line(from + gap * (progress - 1), AppColors.primary);
    for (var i = 0; i < RelationshipSteps.names.length; i++) {
      final center = Offset(from + gap * i, y);
      final reached = progress >= i + 0.94;
      if (reached && i == step - 1) {
        canvas.drawCircle(center, 17, Paint()..color = const Color(0xFFE4D0F5));
      }
      canvas.drawCircle(
        center,
        12,
        Paint()..color = reached ? AppColors.primary : AppColors.lilac,
      );
      if (!reached) {
        canvas.drawCircle(center, 5, Paint()..color = Colors.white);
        continue;
      }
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
    }
  }

  @override
  bool shouldRepaint(_StepsPainter old) =>
      old.progress != progress || old.step != step;
}
