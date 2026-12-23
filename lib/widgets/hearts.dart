import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import 'soft/soft_motion.dart';
import 'soft/soft_shapes.dart';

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

/// 높이 [y]에서 물결치는 수면 아래 영역. [tilt]만큼 오른쪽이 내려간다.
Path liquidPath(
  Rect bounds,
  double y,
  double wave, {
  double t = 0,
  double tilt = 0,
}) {
  final path = Path()..moveTo(bounds.left, bounds.bottom);
  for (var i = 0; i <= 40; i++) {
    final u = i / 40;
    path.lineTo(
      bounds.left + bounds.width * u,
      y - wave * math.sin(u * math.pi * 3.4 + t * 2.2) + tilt * (u - 0.5),
    );
  }
  return path
    ..lineTo(bounds.right, bounds.bottom)
    ..close();
}

/// [level](0~1)만큼 차오른 작은 하트. [live]이면 안이 출렁인다.
class MiniHeart extends StatelessWidget {
  const MiniHeart({
    super.key,
    required this.size,
    this.level = 1,
    this.color = AppColors.pink,
    this.emptyColor = AppColors.blush,
    this.angle = 0,
    this.live = false,
  });

  final double size;
  final double level;
  final Color color;
  final Color emptyColor;
  final double angle;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final box = Size(size, size * 0.91);
    return Transform.rotate(
      angle: angle,
      child:
          live
              ? SoftCanvas(size: box, onPaint: _paint)
              : CustomPaint(size: box, painter: _MiniHeartPainter(this)),
    );
  }

  void _paint(Canvas canvas, Size size, double t) {
    final bounds = Offset.zero & size;
    final heart = heartPath(bounds);
    canvas.drawPath(heart, Paint()..color = level >= 1 ? color : emptyColor);
    if (level <= 0 || level >= 1) return;
    canvas
      ..save()
      ..clipPath(heart)
      ..drawPath(
        liquidPath(
          bounds,
          size.height * (1 - level),
          size.height * 0.07,
          t: t,
        ),
        Paint()..color = color,
      )
      ..restore();
  }
}

class _MiniHeartPainter extends CustomPainter {
  const _MiniHeartPainter(this.heart);

  final MiniHeart heart;

  @override
  void paint(Canvas canvas, Size size) => heart._paint(canvas, size, 0);

  @override
  bool shouldRepaint(_MiniHeartPainter old) =>
      old.heart.level != heart.level ||
      old.heart.color != heart.color ||
      old.heart.emptyColor != heart.emptyColor;
}

/// 호감도 점수만큼 차오르는 큰 하트. 기본값 50에서 얼마나 달라졌는지 함께 보여 준다.
///
/// 누르거나 좌우로 밀면 안이 출렁이고, 호감이 올랐으면 작은 하트가 떠오른다.
class HeartGauge extends StatefulWidget {
  const HeartGauge({super.key, required this.score});

  static const baseline = 50;

  final int score;

  @override
  State<HeartGauge> createState() => _HeartGaugeState();
}

class _HeartGaugeState extends State<HeartGauge> {
  // 기본값에서 시작해 이번 점수까지 차오르거나 내려간다
  late final _level = Spring(
    HeartGauge.baseline.toDouble(),
    stiffness: 26,
    damping: 7,
  );
  final _slosh = Spring(0, stiffness: 60, damping: 2.6);
  final _tilt = Spring(0, stiffness: 60, damping: 4);
  final _floating = <_FloatingHeart>[];
  final _random = math.Random();
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _level.target = widget.score.toDouble();
    _slosh.velocity = 9;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(HeartGauge old) {
    super.didUpdateWidget(old);
    if (old.score == widget.score) return;
    _level.target = widget.score.toDouble();
    _slosh.velocity += 9;
  }

  void _tick(double dt) {
    for (final spring in [_level, _slosh, _tilt]) {
      spring.step(dt);
    }
    for (final heart in _floating) {
      heart.age += dt;
    }
    _floating.removeWhere((heart) => heart.age >= _FloatingHeart.life);
  }

  void _touch(Offset position) {
    if (_still) return;
    HapticFeedback.selectionClick();
    _slosh.velocity += 16;
    if (widget.score <= HeartGauge.baseline || _floating.length > 30) return;
    for (var i = 0; i < 6; i++) {
      _floating.add(
        _FloatingHeart(
          position +
              Offset(
                (_random.nextDouble() - 0.5) * 50,
                -10 - _random.nextDouble() * 20,
              ),
          size: 12 + _random.nextDouble() * 16,
          phase: i.toDouble(),
          color:
              const [
                AppColors.pinkSoft,
                Color(0xFFFFC1D4),
                AppColors.pink,
              ][i % 3],
        ),
      );
    }
  }

  void _drag(double dx) {
    if (_still) return;
    _tilt.velocity += dx * 0.05;
    _slosh.velocity += dx.abs() * 0.05;
  }

  @override
  Widget build(BuildContext context) {
    final score = widget.score;
    final change = score - HeartGauge.baseline;
    final changeText = change > 0 ? '+$change' : '$change';
    return Semantics(
      label: '호감도 $score점, 기본 ${HeartGauge.baseline}점에서 $changeText',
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
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (event) => _touch(event.localPosition),
                      onPointerMove: (event) => _drag(event.localDelta.dx),
                      child: SoftCanvas(
                        onTick: _tick,
                        onPaint:
                            (canvas, size, t) => _paint(canvas, size, t, width),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: height / 2 + 8,
                    child: const Text(
                      '기본\n${HeartGauge.baseline}',
                      style: small,
                    ),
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

  void _paint(Canvas canvas, Size size, double t, double heartWidth) {
    final value = _still ? widget.score.toDouble() : _level.value;
    final stroke = heartWidth * 0.026;
    final bounds = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: heartWidth,
      height: size.height,
    ).deflate(stroke / 2);
    final heart = heartPath(bounds);
    final baseY = bounds.top + bounds.height / 2;
    final levelY = bounds.bottom - bounds.height * (value / 100).clamp(0, 1);
    final wave =
        bounds.height * (0.03 + math.min(0.07, _slosh.value.abs() * 0.05));
    final tilt = _tilt.value * bounds.height * 0.5;
    Path surface(double lift, double amplitude) => liquidPath(
      bounds,
      levelY - lift,
      amplitude,
      t: t + lift * 0.4,
      tilt: tilt,
    );
    final liquid = surface(0, wave);
    final rising = levelY < baseY;

    paintDots(canvas, 0, size.width, baseY);
    canvas
      ..drawPath(heart, Paint()..color = Colors.white)
      ..save()
      ..clipPath(heart)
      // 한 겹 뒤의 옅은 물결
      ..drawPath(
        surface(7, wave * 1.15),
        Paint()..color = const Color(0xFFFFC4D3),
      )
      ..drawPath(
        liquid,
        Paint()..color = rising ? AppColors.pinkWave : AppColors.pink,
      );
    if (rising) {
      // 기본값을 넘은 만큼은 밝은 분홍으로 구분한다
      canvas
        ..save()
        ..clipPath(liquid)
        ..drawRect(
          Rect.fromLTRB(bounds.left, baseY, bounds.right, bounds.bottom),
          Paint()..color = AppColors.pink,
        )
        ..restore();
    }
    // 바닥에서 수면까지 올라오는 물방울. 숫자를 가리지 않게 양옆으로만 지나간다
    final drop = Paint()..color = Colors.white.withValues(alpha: 0.72);
    for (var i = 0; i < 7; i++) {
      final u = (t * 0.13 + i / 7) % 1;
      canvas.drawCircle(
        Offset(
          bounds.left +
              bounds.width * (i.isOdd ? 0.2 + 0.017 * i : 0.8 - 0.03 * i) +
              4 * math.sin(t * 2 + i),
          bounds.bottom - (bounds.bottom - levelY) * u,
        ),
        2.4 + (i % 3) * 1.3,
        drop,
      );
    }
    // 숫자는 하트가 덜 차도 읽히도록 수면 위는 진한 분홍, 아래는 흰색으로 그린다
    final label = '${value.round()}';
    _number(canvas, bounds, label, AppColors.rose);
    canvas.clipPath(liquid);
    _number(canvas, bounds, label, Colors.white);
    canvas
      ..restore()
      ..drawPath(
        heart,
        Paint()
          ..color = AppColors.pink
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = stroke,
      );
    for (final heart in _floating) {
      heart.paint(canvas);
    }
  }

  static void _number(Canvas canvas, Rect bounds, String label, Color color) {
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
}

/// 큰 하트를 눌렀을 때 떠오르며 사라지는 작은 하트.
class _FloatingHeart {
  _FloatingHeart(
    this.start, {
    required this.size,
    required this.phase,
    required this.color,
  });

  static const life = 1.3;

  final Offset start;
  final double size;
  final double phase;
  final Color color;
  double age = 0;

  void paint(Canvas canvas) {
    final rise = age * 100;
    canvas
      ..save()
      ..translate(
        start.dx + 9 * math.sin(rise / 16 + phase),
        start.dy - rise,
      )
      ..rotate(0.3 * math.sin(rise / 22 + phase))
      ..drawPath(
        heartPath(
          Rect.fromCenter(
            center: Offset.zero,
            width: size,
            height: size * 0.91,
          ),
        ),
        Paint()
          ..color = color.withValues(alpha: (1 - age / life).clamp(0.0, 1.0)),
      )
      ..restore();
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
