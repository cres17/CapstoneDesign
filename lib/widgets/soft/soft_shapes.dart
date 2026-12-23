import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

const _turn = math.pi * 2;

/// 점들을 매끄럽게 잇는 닫힌 곡선.
Path closedCurve(List<Offset> points) {
  final n = points.length;
  final path = Path()..moveTo(points[0].dx, points[0].dy);
  for (var i = 0; i < n; i++) {
    final before = points[(i + n - 1) % n];
    final from = points[i];
    final to = points[(i + 1) % n];
    final after = points[(i + 2) % n];
    final a = from + (to - before) / 6;
    final b = to - (after - from) / 6;
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, to.dx, to.dy);
  }
  return path..close();
}

/// 조약돌처럼 둥글고 고르지 않은 도형. [t]에 따라 천천히 일렁이고 [seed]마다 모양이 다르다.
Path blobPath(
  Offset center,
  double rx,
  double ry,
  double t, {
  double wobble = 0.06,
  double seed = 0,
}) {
  const n = 16;
  return closedCurve([
    for (var i = 0; i < n; i++)
      () {
        final a = _turn * i / n;
        final r =
            1 +
            wobble *
                (math.sin(2 * a + t * 0.7 + seed) +
                    0.7 * math.sin(3 * a - t * 0.5 + seed * 2.3));
        return center + Offset(math.cos(a) * rx * r, math.sin(a) * ry * r);
      }(),
  ]);
}

/// 위는 채워지고 아래 끝이 [height]에서 물결치는 판.
Path wavePanelPath(
  double width,
  double height,
  double t, {
  double amplitude = 9,
  double phase = 0,
}) {
  final path =
      Path()
        ..moveTo(0, 0)
        ..lineTo(width, 0);
  for (var i = 48; i >= 0; i--) {
    final u = i / 48;
    path.lineTo(
      width * u,
      height +
          amplitude * math.sin(u * _turn * 1.1 + t * 0.7 + phase) +
          amplitude * 0.35 * math.sin(u * _turn * 2.3 - t * 0.5),
    );
  }
  return path..close();
}

/// 두 사람을 잇는 눈가리개 리본. 두께가 꼬이듯 변하고, 뒤집힌 면은 어둡다.
void paintRibbon(
  Canvas canvas, {
  required double from,
  required double to,
  required double Function(double x) height,
  required double t,
  required double width,
}) {
  if (to - from < 6) return;
  const n = 36;
  // 곡선에 수직인 방향으로 두께를 준다
  final points = [
    for (var i = 0; i <= n; i++)
      () {
        final x = from + (to - from) * i / n;
        final slope = height(x + 0.5) - height(x - 0.5);
        final twist =
            width *
            (0.32 +
                0.78 *
                    math.cos(
                      (i / n - 0.5) * _turn * 0.8 - math.sin(t * 0.5) * 0.9,
                    ));
        final half = math.max(3.6, twist.abs()) / 2;
        final length = math.sqrt(1 + slope * slope);
        return (
          at: Offset(x, height(x)),
          edge: Offset(-slope, 1) * (half / length),
          twist: twist,
        );
      }(),
  ];
  bool isFront(int i) => points[i].twist + points[i + 1].twist > 0;
  for (final front in const [false, true]) {
    final color = front ? Colors.white : const Color(0xFFB98ADB);
    var i = 0;
    while (i < n) {
      if (isFront(i) != front) {
        i++;
        continue;
      }
      // 같은 면이 이어지는 만큼을 한 도형으로 그린다
      final start = i;
      while (i < n && isFront(i) == front) {
        i++;
      }
      final path =
          Path()..addPolygon([
            for (var k = start; k <= i; k++) points[k].at - points[k].edge,
            for (var k = i; k >= start; k--) points[k].at + points[k].edge,
          ], true);
      canvas
        ..drawPath(path, Paint()..color = color)
        // 앞뒤 면의 이음매가 벌어져 보이지 않게 한다
        ..drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
    }
  }
}

/// 서로에게 다가가는 걸음. 살짝 물러섰다가 종종걸음으로 다가가 멈추고 서로 기댄다.
class Walk {
  const Walk._(this.progress, this.hop, this.lean, this.squash);

  /// 출발하고 [seconds]초가 지났을 때. 0 이하면 서 있는 자세다.
  factory Walk.at(double seconds) {
    if (seconds <= 0) return const Walk._(0, 0, 0, 0);
    const ready = 0.17;
    const going = 0.82;
    if (seconds < ready) {
      final s = math.sin(math.pi * seconds / ready);
      return Walk._(-0.05 * s, 0, -0.055 * s, 0.075 * s);
    }
    final u = math.min(1.0, (seconds - ready) / going);
    final rest = math.max(0.0, seconds - ready - going);
    final eased = u < 0.5 ? 2 * u * u : 1 - math.pow(2 - 2 * u, 2) / 2;
    final moving = math.pow(math.max(0, math.sin(math.pi * u)), 0.7).toDouble();
    final step = math.sin(u * math.pi * 3);
    return Walk._(
      eased + 0.03 * math.exp(-6 * rest) * math.sin(13 * rest),
      step.abs() * 9 * moving,
      0.075 * moving + step * 0.05 * moving + 0.055 * (1 - math.exp(-5 * rest)),
      0.055 * moving * math.pow(1 - step.abs(), 3) +
          0.085 * math.exp(-5.5 * rest) * math.sin(15 * rest),
    );
  }

  /// 걸음이 끝나고 자세가 가라앉을 때까지
  static const duration = Duration(milliseconds: 1300);

  /// 다 만난 자세
  static const together = 9.0;

  /// 0은 제자리, 1은 만난 자리
  final double progress;
  final double hop;

  /// 가는 쪽으로 기운 각도(라디안)
  final double lean;
  final double squash;
}

/// 발밑이 [foot]에 놓인 사람. [walk]에 따라 뛰고 기울고 눌린다.
void paintWalker(
  Canvas canvas,
  Offset foot,
  double scale,
  Walk walk, {
  required bool isMe,
  double bob = 0,
}) {
  canvas
    ..save()
    ..translate(foot.dx, foot.dy - walk.hop)
    ..rotate(isMe ? walk.lean : -walk.lean)
    ..scale(1 + walk.squash * 0.8, 1 - walk.squash);
  paintPerson(
    canvas,
    Offset(0, -120 * scale),
    scale,
    isMe: isMe,
    facesRight: isMe,
    bob: bob,
  );
  canvas.restore();
}

/// 눈가리개를 한 사람. 100×120 그림의 위 가운데가 [top]에 온다.
///
/// 나는 보라, 상대는 분홍이다. [facesRight]는 보는 방향, [bob]은 고개의 흔들림이다.
void paintPerson(
  Canvas canvas,
  Offset top,
  double scale, {
  required bool isMe,
  required bool facesRight,
  double bob = 0,
}) {
  final hair = Paint()..color = isMe ? AppColors.deepPurple : AppColors.rose;
  Path shape(double x, double y, List<List<double>> curves) {
    final path = Path()..moveTo(x, y);
    for (final c in curves) {
      path.cubicTo(c[0], c[1], c[2], c[3], c[4], c[5]);
    }
    return path..close();
  }

  canvas
    ..save()
    ..translate(top.dx, top.dy)
    ..scale(facesRight ? scale : -scale, scale)
    ..translate(-50, 0)
    // 몸
    ..drawPath(
      shape(14, 120, const [
        [2, 120, 2, 108, 6, 99],
        [13, 83, 30, 76, 50, 76],
        [70, 76, 87, 83, 94, 99],
        [98, 108, 98, 120, 86, 120],
      ]),
      Paint()..color = isMe ? AppColors.primary : AppColors.pink,
    )
    ..translate(0, bob)
    // 뒷머리
    ..drawPath(
      shape(24, 52, const [
        [16, 24, 32, 9, 52, 9],
        [74, 9, 84, 26, 78, 46],
        [70, 66, 34, 72, 24, 52],
      ]),
      hair,
    )
    // 얼굴
    ..drawPath(
      shape(29, 46, const [
        [29, 28, 40, 22, 53, 22],
        [68, 22, 77, 32, 77, 48],
        [77, 66, 66, 76, 53, 76],
        [39, 76, 29, 64, 29, 46],
      ]),
      Paint()..color = isMe ? const Color(0xFFEEDCFB) : const Color(0xFFFFDDE6),
    )
    // 앞머리
    ..drawPath(
      shape(27, 44, const [
        [26, 20, 42, 12, 55, 13],
        [70, 14, 79, 24, 79, 38],
        [70, 36, 62, 31, 57, 25],
        [50, 34, 40, 39, 27, 44],
      ]),
      hair,
    )
    // 눈가리개
    ..drawPath(
      shape(27, 41, const [
        [40, 46, 62, 46, 79, 39],
        [80, 44, 80, 48, 79, 53],
        [62, 60, 42, 60, 28, 55],
        [26, 50, 26, 46, 27, 41],
      ]),
      Paint()..color = Colors.white,
    );
  final cheek =
      Paint()..color = isMe ? const Color(0xBFE3B5EE) : const Color(0xBFFFB3C7);
  canvas
    ..drawOval(
      Rect.fromCenter(center: const Offset(41, 64), width: 9.2, height: 5.8),
      cheek,
    )
    ..drawOval(
      Rect.fromCenter(center: const Offset(68, 63), width: 8, height: 5.4),
      cheek,
    )
    ..drawPath(
      Path()
        ..moveTo(50, 66)
        ..quadraticBezierTo(55, 70.5, 60, 65.5),
      Paint()
        ..color = hair.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    )
    ..restore();
}

/// [y] 높이에 [from]부터 [to]까지 점을 찍는다.
void paintDots(Canvas canvas, double from, double to, double y) {
  final paint = Paint()..color = AppColors.primary.withValues(alpha: 0.7);
  for (var x = from + 2; x <= to - 1; x += 8) {
    canvas.drawCircle(Offset(x, y), 1.6, paint);
  }
}
