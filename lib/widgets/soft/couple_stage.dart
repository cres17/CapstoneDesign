import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';
import 'soft_motion.dart';
import 'soft_shapes.dart';

/// 홈의 통화 그림. 가운데를 누르거나 [CoupleStageState.start]를 부르면
/// 리본으로 이어진 두 사람이 걸어와 만난 뒤 [onCall]을 부른다.
///
/// 리본 근처를 손가락으로 건드리면 그쪽으로 휜다.
class CoupleStage extends StatefulWidget {
  const CoupleStage({super.key, required this.onCall});

  static const height = 236.0;

  final VoidCallback onCall;

  @override
  State<CoupleStage> createState() => CoupleStageState();
}

class CoupleStageState extends State<CoupleStage> {
  final _scene = _CoupleScene();
  final _press = Spring(0, stiffness: 260, damping: 14);
  final _ripples = <double>[];

  /// 걷기 시작한 뒤 지난 시간. 서 있으면 null
  double? _walking;

  Future<void> start() async {
    if (_walking != null) return;
    HapticFeedback.lightImpact();
    if (!MediaQuery.disableAnimationsOf(context)) {
      _walking = 0;
      _ripples.add(0);
      await Future<void>.delayed(Walk.duration);
      if (!mounted) return;
    }
    widget.onCall();
    // 통화 화면이 덮은 뒤에 처음 자리로 돌려놓는다
    await Future<void>.delayed(const Duration(milliseconds: 500));
    _walking = null;
  }

  void _tick(double dt) {
    _scene.step(dt);
    _press.step(dt);
    final before = _walking;
    if (before != null) {
      final now = _walking = before + dt;
      // 두 사람이 만나는 순간 물결이 한 번 더 퍼진다
      if (before < 1.01 && now >= 1.01) _ripples.add(0);
    }
    for (var i = _ripples.length - 1; i >= 0; i--) {
      _ripples[i] += dt * 1.1;
      if (_ripples[i] >= 1) _ripples.removeAt(i);
    }
  }

  void _paint(Canvas canvas, Size size, double t) {
    final scale = _CoupleScene.scaleOf(size);
    final middle = _CoupleScene.middleOf(size);
    canvas.drawPath(
      blobPath(
        middle + const Offset(0, 12),
        size.width * 0.48,
        size.height * 0.46,
        t * 0.8,
        wobble: 0.045,
        seed: 1,
      ),
      Paint()..color = const Color(0xFFE0CAF4),
    );
    final walking = _walking ?? 0;
    _scene.paint(canvas, size, t, walking);

    // 통화 버튼은 두 사람에게 자리를 내주고 머리 위로 떠오른다
    final rise = Curves.easeInOutCubic.transform(
      ((walking - 0.12) / 0.62).clamp(0.0, 1.0),
    );
    final button = scale * (1 - _press.value * 0.1) * (1 - 0.4 * rise);
    final center = middle - Offset(0, _CoupleScene.buttonLift * scale * rise);
    for (final ripple in _ripples) {
      final radius = 48 * button + ripple * 110;
      canvas.drawPath(
        blobPath(center, radius, radius, t, wobble: 0.05, seed: 2),
        Paint()
          ..color = const Color(
            0xFFB98ADB,
          ).withValues(alpha: (1 - ripple) * 0.5),
      );
    }
    _paintCallButton(canvas, center, button, t);
  }

  @override
  Widget build(BuildContext context) {
    // 아래 '상대방과 연결하기' 버튼과 같은 동작이라 화면 낭독기에는 버튼만 알린다
    return ExcludeSemantics(
      child: Listener(
        onPointerDown: (event) => _scene.touch(event.localPosition),
        onPointerMove: (event) => _scene.touch(event.localPosition),
        onPointerUp: (_) => _scene.release(),
        onPointerCancel: (_) => _scene.release(),
        child: SizedBox(
          height: CoupleStage.height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: _CoupleHero(
                  child: SoftCanvas(onPaint: _paint, onTick: _tick),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _press.target = 1,
                onTapUp: (_) => _press.target = 0,
                onTapCancel: () => _press.target = 0,
                onTap: start,
                child: const SizedBox.square(dimension: 112),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 만나서 나란히 있는 두 사람. [searching]이면 둘레로 물결이 퍼지고 통화 버튼이 떠 있다.
///
/// 홈에서 통화 화면으로 넘어갈 때 [CoupleStage]의 두 사람이 이 자리로 이어진다.
class CoupleWaiting extends StatefulWidget {
  const CoupleWaiting({super.key, this.searching = true});

  final bool searching;

  @override
  State<CoupleWaiting> createState() => _CoupleWaitingState();
}

class _CoupleWaitingState extends State<CoupleWaiting> {
  final _scene = _CoupleScene(near: true);

  void _paint(Canvas canvas, Size size, double t) {
    final middle = _CoupleScene.middleOf(size);
    final scale = _CoupleScene.scaleOf(size);
    if (widget.searching) {
      for (var i = 3; i >= 0; i--) {
        final r = (t * 0.28 + i / 4) % 1;
        final radius = (60 + r * 110) * scale;
        canvas.drawPath(
          blobPath(
            middle + const Offset(0, 12),
            radius,
            radius,
            t + i,
            wobble: 0.05,
            seed: i.toDouble(),
          ),
          Paint()
            ..color = const Color(0xFFD9BDF0).withValues(alpha: (1 - r) * 0.6),
        );
      }
    } else {
      canvas.drawPath(
        blobPath(
          middle + const Offset(0, 12),
          118 * scale,
          94 * scale,
          t,
          seed: 3,
        ),
        Paint()..color = AppColors.lilac,
      );
    }
    _scene.paint(canvas, size, t, Walk.together);
    if (widget.searching) {
      _paintCallButton(
        canvas,
        middle -
            Offset(0, _CoupleScene.buttonLift * scale - 3 * math.sin(t * 1.8)),
        scale * (0.6 + 0.03 * math.sin(t * 3.6)),
        t,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: CoupleStage.height,
      width: double.infinity,
      child:
          widget.searching
              ? _CoupleHero(
                child: SoftCanvas(onPaint: _paint, onTick: _scene.step),
              )
              : SoftCanvas(onPaint: _paint, onTick: _scene.step),
    ),
  );
}

class _CoupleHero extends StatelessWidget {
  const _CoupleHero({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Hero(tag: 'couple', transitionOnUserGestures: true, child: child);
}

/// 리본으로 이어진 두 사람의 자리와 움직임. 홈과 통화 대기 화면이 같은 자리에 그린다.
class _CoupleScene {
  _CoupleScene({bool near = false})
    : _sag = Spring(near ? _mostSag : 0, stiffness: 70, damping: 6);

  /// 다 모였을 때 통화 버튼이 떠오르는 높이
  static const buttonLift = 88.0;
  static const _mostSag = 24.0;

  /// 화면 가장자리와 가운데에서 사람까지의 거리
  static const _edge = 48.0;
  static const _near = 49.0;

  final Spring _sag;
  final _bend = Spring(0, stiffness: 120, damping: 7);
  double _touchX = 0;

  static double scaleOf(Size size) => (size.width / 342).clamp(0.78, 1.0);
  static Offset middleOf(Size size) =>
      Offset(size.width / 2, size.height / 2 - 4);

  void touch(Offset position) {
    _touchX = position.dx;
    _bend.target = ((position.dy - CoupleStage.height / 2) * 1.1).clamp(
      -46.0,
      46.0,
    );
  }

  void release() => _bend.target = 0;

  void step(double dt) {
    _sag.step(dt);
    _bend.step(dt);
  }

  void paint(Canvas canvas, Size size, double t, double seconds) {
    final scale = scaleOf(size);
    final middle = middleOf(size);
    final w = size.width;
    final me = Walk.at(seconds);
    // 상대가 한 박자 늦게 따라 움직인다
    final partner = Walk.at(seconds - 0.09);
    final start = _edge * scale;
    final distance = w / 2 - start - _near * scale;
    final myX = start + me.progress * distance;
    final partnerX = w - start - partner.progress * distance;

    // 리본 길이는 그대로라 두 사람이 가까워질수록 아래로 늘어진다
    final left = myX + 20 * scale + me.lean * 70;
    final right = partnerX - 20 * scale - partner.lean * 70;
    final full = w - 2 * start - 40 * scale;
    final now = right - left;
    final stretch = (now / full).clamp(0.0, 1.1);
    _sag.target = math.min(
      _mostSag * scale,
      math.sqrt(math.max(0, full * full - now * now)) * 0.13,
    );
    double ribbon(double x) {
      final u = ((x - left) / now).clamp(0.0, 1.0);
      return middle.dy -
          1 -
          (me.hop * (1 - u) + partner.hop * u) +
          13 *
              stretch *
              math.sin((x - 66) / (w - 132) * math.pi * 2.1 + t * 1.3) +
          _sag.value * math.sin(math.pi * u) +
          _bend.value * math.exp(-math.pow((x - _touchX) / 62, 2));
    }

    paintRibbon(
      canvas,
      from: left,
      to: right,
      height: ribbon,
      t: t,
      width: (14 + 6 * stretch) * scale,
    );
    final ground = middle.dy + 72 * scale;
    paintWalker(
      canvas,
      Offset(myX, ground),
      scale,
      me,
      isMe: true,
      bob: math.sin(t * 1.4) * 1.6,
    );
    paintWalker(
      canvas,
      Offset(partnerX, ground),
      scale,
      partner,
      isMe: false,
      bob: math.sin(t * 1.4 + 1.3) * 1.6,
    );
  }
}

void _paintCallButton(Canvas canvas, Offset center, double scale, double t) {
  final halo = 58 * scale + 3 * math.sin(t * 2);
  final radius = 47 * scale;
  final line =
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
  canvas
    ..drawPath(
      blobPath(center, halo, halo, t * 1.3, seed: 2),
      Paint()..color = AppColors.primary.withValues(alpha: 0.2),
    )
    ..drawPath(
      blobPath(center, radius, radius, t * 1.5, wobble: 0.05, seed: 4),
      Paint()
        ..shader = AppColors.button.createShader(
          Rect.fromCircle(center: center, radius: radius),
        ),
    )
    ..save()
    ..translate(center.dx, center.dy)
    ..scale(scale)
    ..drawRRect(
      RRect.fromLTRBR(-21, -12, 7, 12, const Radius.circular(8)),
      line,
    )
    ..drawPath(
      Path()
        ..moveTo(8, -3)
        ..lineTo(20, -9)
        ..lineTo(20, 9)
        ..lineTo(8, 3),
      line,
    )
    ..restore();
}
