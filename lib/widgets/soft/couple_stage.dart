import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';
import 'soft_motion.dart';
import 'soft_shapes.dart';

/// 홈의 통화 그림. 가운데를 누르거나 [CoupleStageState.start]를 부르면
/// 두 사람이 걸어와 만난 뒤 [onCall]을 부른다. 사람을 누르면 폴짝 뛴다.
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

  void _jump(Offset position) {
    if (_walking != null || MediaQuery.disableAnimationsOf(context)) return;
    HapticFeedback.selectionClick();
    _scene.jump(isMe: position.dx < context.size!.width / 2);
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
      child: SizedBox(
        width: double.infinity,
        height: CoupleStage.height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTapDown: (details) => _jump(details.localPosition),
                child: _CoupleHero(
                  child: SoftCanvas(onPaint: _paint, onTick: _tick),
                ),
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
  final _scene = _CoupleScene();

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

/// 두 사람의 자리와 움직임. 홈과 통화 대기 화면이 같은 자리에 그린다.
class _CoupleScene {
  /// 다 모였을 때 통화 버튼이 떠오르는 높이
  static const buttonLift = 88.0;

  /// 화면 가장자리와 가운데에서 사람까지의 거리
  static const _edge = 48.0;
  static const _near = 49.0;

  final _myJump = Spring(0, stiffness: 210, damping: 9);
  final _partnerJump = Spring(0, stiffness: 210, damping: 9);

  static double scaleOf(Size size) => (size.width / 342).clamp(0.78, 1.0);
  static Offset middleOf(Size size) =>
      Offset(size.width / 2, size.height / 2 - 4);

  void jump({required bool isMe}) =>
      (isMe ? _myJump : _partnerJump).velocity += 13;

  void step(double dt) {
    _myJump.step(dt);
    _partnerJump.step(dt);
  }

  void paint(Canvas canvas, Size size, double t, double seconds) {
    final scale = scaleOf(size);
    final start = _edge * scale;
    final distance = size.width / 2 - start - _near * scale;
    final ground = middleOf(size).dy + 72 * scale;
    final me = Walk.at(seconds).jumping(_myJump);
    // 상대가 한 박자 늦게 따라 움직인다
    final partner = Walk.at(seconds - 0.09).jumping(_partnerJump);
    paintWalker(
      canvas,
      Offset(start + me.progress * distance, ground),
      scale,
      me,
      isMe: true,
      bob: math.sin(t * 1.4) * 1.6,
    );
    paintWalker(
      canvas,
      Offset(size.width - start - partner.progress * distance, ground),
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
