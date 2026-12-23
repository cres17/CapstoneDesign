import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import 'dotted_line.dart';

/// [bounds]를 채우는 하트.
Path heartPath(Rect bounds) {
  // 390×356으로 그린 좌우 대칭 하트를 옮겨 온다
  Offset at(double x, double y) => Offset(
    bounds.left + bounds.width * (x - 4) / 382,
    bounds.top + bounds.height * (y - 4) / 348,
  );
  final path = Path();
  void curve(double a, double b, double c, double d, double e, double f) {
    final p1 = at(a, b), p2 = at(c, d), p3 = at(e, f);
    path.cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);
  }

  final start = at(195, 62);
  path.moveTo(start.dx, start.dy);
  curve(214, 22, 246, 4, 286, 4);
  curve(346, 4, 386, 48, 386, 106);
  curve(386, 200, 262, 296, 195, 352);
  curve(128, 296, 4, 200, 4, 106);
  curve(4, 48, 44, 4, 104, 4);
  curve(144, 4, 176, 22, 195, 62);
  return path..close();
}

/// 높이 [y]에서 물결치는 수면 아래 영역.
Path liquidPath(Rect bounds, double y, double wave) {
  final step = bounds.width / 4;
  final path = Path()..moveTo(bounds.left, y);
  for (var i = 0; i < 4; i++) {
    final x = bounds.left + step * i;
    path.quadraticBezierTo(
      x + step / 2,
      y + (i.isEven ? -wave : wave),
      x + step,
      y,
    );
  }
  return path
    ..lineTo(bounds.right, bounds.bottom)
    ..lineTo(bounds.left, bounds.bottom)
    ..close();
}

/// [level](0~1)만큼 차오른 작은 하트.
class MiniHeart extends StatelessWidget {
  const MiniHeart({
    super.key,
    required this.size,
    this.level = 1,
    this.color = AppColors.pink,
    this.emptyColor = AppColors.blush,
    this.angle = 0,
  });

  final double size;
  final double level;
  final Color color;
  final Color emptyColor;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: CustomPaint(
        size: Size(size, size * 0.91),
        painter: _MiniHeartPainter(level.clamp(0, 1), color, emptyColor),
      ),
    );
  }
}

class _MiniHeartPainter extends CustomPainter {
  const _MiniHeartPainter(this.level, this.color, this.emptyColor);

  final double level;
  final Color color;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final heart = heartPath(bounds);
    canvas.drawPath(heart, Paint()..color = level >= 1 ? color : emptyColor);
    if (level <= 0 || level >= 1) return;
    canvas
      ..save()
      ..clipPath(heart)
      ..drawPath(
        liquidPath(bounds, size.height * (1 - level), size.height * 0.08),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_MiniHeartPainter old) =>
      old.level != level || old.color != color || old.emptyColor != emptyColor;
}

/// 호감도 점수만큼 차오르는 큰 하트. 기본값 50에서 얼마나 달라졌는지 함께 보여 준다.
class HeartGauge extends StatelessWidget {
  const HeartGauge({super.key, required this.score});

  static const baseline = 50;

  final int score;

  @override
  Widget build(BuildContext context) {
    final change = score - baseline;
    final changeText = change > 0 ? '+$change' : '$change';
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: '호감도 $score점, 기본 $baseline점에서 $changeText',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = (box.maxWidth * 0.78).clamp(160.0, 300.0);
          final height = width * 0.91;
          const small = TextStyle(
            fontSize: 13,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: AppColors.deepPurple,
          );
          return SizedBox(
            height: height,
            child: MediaQuery.withNoTextScaling(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: TweenAnimationBuilder<double>(
                      // 기본값에서 시작해 이번 점수까지 차오르거나 내려간다
                      key: ValueKey(score),
                      tween: Tween(
                        begin: still ? score.toDouble() : baseline.toDouble(),
                        end: score.toDouble(),
                      ),
                      duration:
                          still
                              ? Duration.zero
                              : const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder:
                          (_, level, _) => CustomPaint(
                            painter: _GaugePainter(level / 100, '$score', width),
                          ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: height / 2 + 8,
                    child: const Text('기본\n$baseline', style: small),
                  ),
                  if (change != 0)
                    Positioned(
                      right: 12,
                      top: change > 0 ? height / 2 - 46 : height / 2 + 38,
                      child: CustomPaint(
                        size: const Size(22, 38),
                        painter: _ArrowPainter(rising: change > 0),
                      ),
                    ),
                  Positioned(
                    right: 0,
                    top: height / 2 + 4,
                    child: Text(
                      changeText,
                      style: TextStyle(
                        fontFamily: AppTheme.numberFamily,
                        fontSize: 25,
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                        color:
                            change >= 0 ? AppColors.rose : AppColors.deepPurple,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 손으로 그린 듯 살짝 휜 화살표.
class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.rising});

  final bool rising;

  @override
  void paint(Canvas canvas, Size size) {
    if (!rising) {
      canvas
        ..translate(0, size.height)
        ..scale(1, -1);
    }
    final path =
        Path()
          ..moveTo(11, 38)
          ..cubicTo(6, 24, 14, 14, 11, 2)
          ..moveTo(1, 12)
          ..lineTo(11, 1)
          ..lineTo(21, 11);
    canvas.drawPath(
      path,
      Paint()
        ..color = rising ? AppColors.pink : AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.rising != rising;
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.level, this.label, this.heartWidth);

  final double level;
  final String label;
  final double heartWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = heartWidth * 0.026;
    final bounds = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: heartWidth,
      height: size.height,
    ).deflate(stroke / 2);
    final heart = heartPath(bounds);
    final baseY = bounds.top + bounds.height / 2;
    final levelY = bounds.bottom - bounds.height * level.clamp(0.0, 1.0);

    paintDots(canvas, 0, size.width, baseY);

    canvas.drawPath(heart, Paint()..color = Colors.white);
    final liquid = liquidPath(bounds, levelY, bounds.height * 0.05);
    canvas
      ..save()
      ..clipPath(heart);
    if (levelY < baseY) {
      // 기본값을 넘은 만큼은 밝은 분홍으로 구분한다
      canvas
        ..drawPath(liquid, Paint()..color = AppColors.pinkWave)
        ..drawRect(
          Rect.fromLTRB(bounds.left, baseY, bounds.right, bounds.bottom),
          Paint()..color = AppColors.pink,
        );
    } else {
      canvas.drawPath(liquid, Paint()..color = AppColors.pink);
    }
    // 수면 아래 물방울. 얕게 차면 하트 밖으로 나가는 것은 잘린다
    final drop = Paint()..color = Colors.white.withValues(alpha: 0.72);
    for (final (x, depth, radius) in const [
      (0.235, 0.064, 0.018),
      (0.67, 0.076, 0.014),
      (0.785, 0.05, 0.021),
    ]) {
      canvas.drawCircle(
        Offset(
          bounds.left + bounds.width * x,
          levelY + bounds.height * depth,
        ),
        bounds.width * radius,
        drop,
      );
    }
    // 숫자는 하트가 덜 차도 읽히도록 수면 위는 진한 분홍, 아래는 흰색으로 그린다
    _number(canvas, bounds, AppColors.rose);
    canvas.clipPath(
      levelY < baseY
          ? (Path()..addRect(
            Rect.fromLTRB(bounds.left, baseY, bounds.right, bounds.bottom),
          ))
          : liquid,
    );
    _number(canvas, bounds, Colors.white);
    canvas.restore();
    canvas.drawPath(
      heart,
      Paint()
        ..color = AppColors.pink
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = stroke,
    );
  }

  void _number(Canvas canvas, Rect bounds, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: AppTheme.numberFamily,
          fontSize: bounds.width * (label.length > 2 ? 0.28 : 0.345),
          height: 1,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(
        bounds.center.dx - painter.width / 2,
        bounds.top + bounds.height * 0.515,
      ),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.level != level || old.label != label || old.heartWidth != heartWidth;
}
