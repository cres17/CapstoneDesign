import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';
import 'soft_motion.dart';
import 'soft_shapes.dart';

/// 두 사람 사이의 구불구불한 길과 가운데 핀. 핀은 누르면 튀어 오른다.
///
/// [searching]이면 두 사람이 길을 따라 걸어와 핀 안으로 쏙 들어간다.
class MiddlePointStage extends StatefulWidget {
  const MiddlePointStage({
    super.key,
    required this.searching,
    required this.partnerName,
  });

  static const height = 270.0;

  /// 두 사람이 핀 안에 자리 잡을 때까지
  static const arrival = Duration(milliseconds: 2000);

  final bool searching;
  final String partnerName;

  @override
  State<MiddlePointStage> createState() => _MiddlePointStageState();
}

class _MiddlePointStageState extends State<MiddlePointStage> {
  /// 나와 상대가 핀으로 뛰어드는 때(초)와 걸리는 시간
  static const _leap = [0.98, 1.2];
  static const _leapTime = 0.4;

  final _pin = Spring(0, stiffness: 190, damping: 9);
  final _gulp = Spring(0, stiffness: 240, damping: 10);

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
      // 한 사람씩 들어올 때마다 핀이 꿀꺽하고, 다 들어오면 튀어 오른다
      for (final leap in _leap) {
        final inside = leap + _leapTime;
        if (before >= inside || now < inside) continue;
        _gulp.velocity += 11;
        if (leap == _leap.last) _pin.velocity += 10;
      }
    }
    _pin.step(dt);
    _gulp.step(dt);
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
    final lift = _pin.value * 46 + (math.sin(t * 1.6) * 5).abs();
    final squash =
        (_pin.velocity * 0.012).clamp(-0.25, 0.25) - _gulp.value * 0.16;
    final foot = Offset(w / 2, road(w / 2));
    _paintPin(canvas, foot, lift, squash, t, seconds);

    final hole = foot - Offset(0, lift + 63);
    for (final (index, isMe) in const [true, false].indexed) {
      final leap = ((seconds - _leap[index]) / _leapTime).clamp(0.0, 1.0);
      if (leap >= 1) continue;
      final walk = Walk.at(seconds * 1.12 - index * 0.09);
      final moved = walk.progress * (w / 2 - edge - 38);
      final x = isMe ? edge - 8 + moved : w - edge + 8 - moved;
      final ground = Offset(x, road(x.clamp(edge, w - edge)) + 15);
      if (leap <= 0) {
        paintWalker(
          canvas,
          ground,
          0.76,
          walk,
          isMe: isMe,
          bob: math.sin(t * 1.4 + index) * 1.6,
        );
        continue;
      }
      // 몸 가운데가 핀 구멍으로 빨려 들어가듯 작아지며 뛰어든다
      final eased = Curves.easeInOut.transform(leap);
      final arc = math.sin(math.pi * leap);
      final scale = 0.76 * (1 - 0.74 * eased);
      final center =
          Offset.lerp(ground - const Offset(0, 46), hole, eased)! -
          Offset(0, 20 * arc);
      paintWalker(
        canvas,
        center + Offset(0, 60 * scale),
        scale,
        Walk.leaping(arc),
        isMe: isMe,
      );
    }
  }

  static Path _hole(double t, double radius) => blobPath(
    const Offset(0, -48),
    radius,
    radius - 0.5,
    t,
    wobble: 0.05,
    seed: 2,
  );

  static void _paintPin(
    Canvas canvas,
    Offset foot,
    double lift,
    double squash,
    double t,
    double seconds,
  ) {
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
      ..drawPath(_hole(t, 20), Paint()..color = Colors.white);

    // 핀 안에 들어온 사람은 아래에서 고개를 내민다
    canvas
      ..save()
      ..clipPath(_hole(t, 20));
    for (final (index, isMe) in const [true, false].indexed) {
      final since = seconds - _leap[index] - _leapTime;
      if (since < 0) continue;
      final rise = Curves.easeOutBack.transform((since / 0.24).clamp(0.0, 1.0));
      paintPerson(
        canvas,
        Offset(isMe ? -8.5 : 8.5, -62 + 22 * (1 - rise)),
        0.3,
        isMe: isMe,
        facesRight: isMe,
        bob: math.sin(t * 3 + index) * 1.5,
      );
    }
    canvas.restore();
    if (seconds >= _leap.first + _leapTime) {
      // 상대의 옷이 핀과 같은 분홍이라 흰 테를 둘러 나눈다
      canvas.drawPath(
        _hole(t, 19),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2,
      );
    }

    // 뛰어드는 동안 포크와 나이프는 자리를 비켜 준다
    final icon =
        1 - ((seconds - _leap.first) / _leapTime * 1.6).clamp(0.0, 1.0);
    if (icon > 0) {
      canvas
        ..translate(0, -48)
        ..scale(icon)
        ..drawPath(
          Path()
            ..moveTo(-9, -9)
            ..lineTo(-9, -4)
            ..quadraticBezierTo(-9, 0, -5.5, 0)
            ..quadraticBezierTo(-2, 0, -2, -4)
            ..lineTo(-2, -9)
            ..moveTo(-5.5, -9)
            ..lineTo(-5.5, 10)
            ..moveTo(6.5, 10)
            ..lineTo(6.5, -9)
            ..quadraticBezierTo(2, -6, 2.5, 2)
            ..lineTo(6.5, 2),
          Paint()
            ..color = AppColors.pink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.7
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
    }
    canvas.restore();
  }

  /// 서 있는 사람의 발밑에 적는 이름. 걷기 시작하면 사라진다.
  Widget _buildName(String name, Color color) => SizedBox(
    width: 92,
    child: Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontSize: 14.5,
        color: color,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: GestureDetector(
      onTap: _jump,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SoftCanvas(
            size: const Size(double.infinity, MiddlePointStage.height),
            onTick: _tick,
            onPaint: _paint,
          ),
          // 두 사람은 양 끝에서 38만큼 안쪽에 서 있다
          Positioned(
            left: -8,
            right: -8,
            top: MiddlePointStage.height * 0.5 + 58,
            child: AnimatedOpacity(
              opacity: widget.searching ? 0 : 1,
              duration:
                  _still ? Duration.zero : const Duration(milliseconds: 200),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildName('나', AppColors.primary),
                  _buildName(widget.partnerName, AppColors.rose),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
