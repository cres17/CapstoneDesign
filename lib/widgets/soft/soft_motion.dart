import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// 목표까지 출렁이며 따라가는 값.
class Spring {
  Spring(this.value, {required this.stiffness, required this.damping})
    : target = value;

  double value;
  double target;
  double velocity = 0;
  final double stiffness;
  final double damping;

  void step(double dt) {
    velocity += ((target - value) * stiffness - velocity * damping) * dt;
    value += velocity * dt;
  }
}

typedef SoftPaint = void Function(Canvas canvas, Size size, double t);

/// 시간에 따라 계속 다시 그리는 그림. [child]가 있으면 그 뒤에 그린다.
///
/// 휴대폰에서 애니메이션을 줄이도록 설정했으면 멈춘 그림 한 장만 그린다.
/// 다른 화면에 가려진 동안에는 시간이 흐르지 않는다.
class SoftCanvas extends StatefulWidget {
  const SoftCanvas({
    super.key,
    required this.onPaint,
    this.onTick,
    this.size = Size.zero,
    this.child,
  });

  final SoftPaint onPaint;

  /// 그리기 전에 지난 시간(초)을 받아 용수철 값을 움직인다.
  final ValueChanged<double>? onTick;
  final Size size;
  final Widget? child;

  @override
  State<SoftCanvas> createState() => _SoftCanvasState();
}

class _SoftCanvasState extends State<SoftCanvas>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0.8);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) {
      _ticker.stop();
    } else if (!still && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    // 가려졌다 돌아왔을 때 한꺼번에 움직이지 않게 한다
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.032);
    _last = elapsed;
    widget.onTick?.call(dt);
    _time.value += dt;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: widget.size,
      painter: _SoftPainter(widget.onPaint, _time),
      child: widget.child,
    ),
  );
}

class _SoftPainter extends CustomPainter {
  _SoftPainter(this.onPaint, this.time) : super(repaint: time);

  final SoftPaint onPaint;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) => onPaint(canvas, size, time.value);

  @override
  bool shouldRepaint(_SoftPainter old) => true;
}

/// 누르면 말랑하게 줄었다가 튕겨 돌아온다. 누르는 동작은 [child]가 받는다.
class Squish extends StatefulWidget {
  const Squish({super.key, required this.child, this.scale = 0.95});

  final Widget child;
  final double scale;

  @override
  State<Squish> createState() => _SquishState();
}

class _SquishState extends State<Squish> {
  bool _down = false;

  void _set(bool down) {
    if (mounted && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !still ? widget.scale : 1,
        duration: Duration(milliseconds: _down ? 90 : 380),
        curve: _down ? Curves.easeOut : const Cubic(0.3, 1.9, 0.4, 1),
        child: widget.child,
      ),
    );
  }
}

/// 처음 나타날 때 한 번 움직인다. [order]가 클수록 조금 늦게 시작한다.
class Appear extends StatelessWidget {
  /// 아래에서 떠오른다.
  const Appear.rise({super.key, required this.child, this.order = 0})
    : origin = null;

  /// [origin]에서 톡 튀어나온다.
  const Appear.pop({
    super.key,
    required this.child,
    required Alignment this.origin,
    this.order = 0,
  });

  final Widget child;
  final int order;
  final Alignment? origin;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final wait = 80 * order.clamp(0, 6);
    final total = 520 + wait;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(wait / total, 1, curve: const Cubic(0.2, 1.35, 0.3, 1)),
      child: child,
      builder: (_, value, child) {
        final origin = this.origin;
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child:
              origin == null
                  ? Transform.translate(
                    offset: Offset(0, 34 * (1 - value)),
                    child: child,
                  )
                  : Transform.scale(
                    scale: 0.6 + 0.4 * value,
                    alignment: origin,
                    child: child,
                  ),
        );
      },
    );
  }
}
