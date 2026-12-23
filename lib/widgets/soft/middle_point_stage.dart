import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';
import 'soft_motion.dart';
import 'soft_shapes.dart';

/// 두 사람 사이의 구불구불한 길과 가운데 핀. 핀은 누르면 튀어 오른다.
///
/// [searching]이면 두 사람이 길을 따라 가운데로 걸어온다.
class MiddlePointStage extends StatefulWidget {
  const MiddlePointStage({super.key, required this.searching});

  static const height = 270.0;

  final bool searching;

  @override
  State<MiddlePointStage> createState() => _MiddlePointStageState();
}

class _MiddlePointStageState extends State<MiddlePointStage> {
  final _pin = Spring(0, stiffness: 190, damping: 9);

  /// 걷기 시작한 뒤 지난 시간. 찾는 중이 아니면 null
  double? _walking;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    if (widget.searching) _walking = 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(MiddlePointStage old) {
    super.didUpdateWidget(old);
    if (widget.searching != old.searching) {
      _walking = widget.searching ? 0 : null;
    }
  }

  void _tick(double dt) {
    final before = _walking;
    if (before != null) {
      final now = _walking = before + dt;
      // 두 사람이 도착하면 핀이 튀어 오른다
      if (before < 0.82 && now >= 0.82) _pin.velocity += 15;
    }
    _pin.step(dt);
  }

  void _jump() {
    if (_still) return;
    HapticFeedback.selectionClick();
    _pin.velocity += 13;
  }

  void _paint(Canvas canvas, Size size, double t) {
    final w = size.width;
    final y = size.height * 0.5;
    void blob(Offset at, double rx, double ry, double seed, Color color) =>
        canvas.drawPath(
          blobPath(at, rx, ry, t * 0.8, seed: seed),
          Paint()..color = color,
        );
    blob(Offset(w / 2, y), w * 0.47, size.height * 0.46, 1, AppColors.lilac);
    const grass = Color(0xFFD6F0E0);
    blob(Offset(w * 0.24, y - 66), 38, 21, 5, grass);
    blob(Offset(w * 0.79, y + 82), 33, 17, 8, grass);

    const edge = 46.0;
    double road(double x) =>
        y + 38 + 20 * math.sin((x - edge) / (w - edge * 2) * math.pi * 2);
    final path = Path()..moveTo(edge, road(edge));
    for (var x = edge; x <= w - edge; x += 4) {
      path.lineTo(x, road(x));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17
        ..strokeCap = StrokeCap.round,
    );
    // 점들이 양쪽에서 가운데로 흐른다
    final dot = Paint()..color = const Color(0xFFC79FE6);
    for (var d = (t * 9) % 9; d < w / 2 - edge; d += 9) {
      canvas
        ..drawCircle(Offset(edge + d, road(edge + d)), 1.6, dot)
        ..drawCircle(Offset(w - edge - d, road(w - edge - d)), 1.6, dot);
    }

    final seconds = _still && widget.searching ? Walk.together : _walking ?? 0;
    for (final isMe in const [true, false]) {
      final walk = Walk.at(isMe ? seconds : seconds - 0.09);
      final moved = walk.progress * (w / 2 - edge - 18);
      final x = isMe ? edge - 8 + moved : w - edge + 8 - moved;
      paintWalker(
        canvas,
        Offset(x, road(x.clamp(edge, w - edge)) + 15),
        0.76,
        walk,
        isMe: isMe,
        bob: math.sin(t * 1.4 + (isMe ? 0 : 1)) * 1.6,
      );
    }

    final lift = _pin.value * 46 + (math.sin(t * 1.6) * 5).abs();
    final squash = (_pin.velocity * 0.012).clamp(-0.25, 0.25);
    final foot = Offset(w / 2, road(w / 2));
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: foot + const Offset(0, 3),
          width: (34 - lift * 0.24).clamp(8.0, 40.0),
          height: 10,
        ),
        Paint()..color = AppColors.deepPurple.withValues(alpha: 0.25),
      )
      ..save()
      ..translate(foot.dx, foot.dy - lift)
      ..scale(1.32 * (1 - squash), 1.32 * (1 + squash))
      ..drawPath(
        Path()
          ..cubicTo(-7, -11, -30, -24, -30, -48)
          ..cubicTo(-30, -67, -16, -78, 0, -78)
          ..cubicTo(16, -78, 30, -67, 30, -48)
          ..cubicTo(30, -24, 7, -11, 0, 0)
          ..close(),
        Paint()..color = AppColors.pink,
      )
      ..drawPath(
        blobPath(const Offset(0, -48), 18.5, 18, t, wobble: 0.05, seed: 2),
        Paint()..color = Colors.white,
      )
      // 포크와 나이프
      ..drawPath(
        Path()
          ..moveTo(-9, -57)
          ..lineTo(-9, -52)
          ..quadraticBezierTo(-9, -48, -5.5, -48)
          ..quadraticBezierTo(-2, -48, -2, -52)
          ..lineTo(-2, -57)
          ..moveTo(-5.5, -57)
          ..lineTo(-5.5, -38)
          ..moveTo(6.5, -38)
          ..lineTo(6.5, -57)
          ..quadraticBezierTo(2, -54, 2.5, -46)
          ..lineTo(6.5, -46),
        Paint()
          ..color = AppColors.pink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: GestureDetector(
      onTap: _jump,
      child: SoftCanvas(
        size: const Size(double.infinity, MiddlePointStage.height),
        onTick: _tick,
        onPaint: _paint,
      ),
    ),
  );
}
