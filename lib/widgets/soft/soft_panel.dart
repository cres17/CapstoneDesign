import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import 'soft_motion.dart';
import 'soft_shapes.dart';

/// 아래가 물결치는 연보라 판. 물결이 놓일 자리만큼 아래를 비워 둔다.
class WavePanel extends StatelessWidget {
  const WavePanel({super.key, required this.child});

  static const _waveRoom = 34.0;

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: SoftCanvas(
      onPaint: (canvas, size, t) {
        final edge = size.height - 16;
        canvas
          ..drawPath(
            wavePanelPath(size.width, edge, t, phase: 1.4),
            Paint()..color = const Color(0xFFE9D8F7),
          )
          ..drawPath(
            wavePanelPath(size.width, edge - 13, t),
            Paint()..color = AppColors.lavender,
          )
          ..drawPath(
            blobPath(Offset(size.width - 34, 58), 74, 66, t, seed: 3),
            Paint()..color = const Color(0xFFFFE1EA),
          )
          ..drawPath(
            blobPath(
              Offset(8, size.height * 0.33),
              54,
              62,
              t,
              wobble: 0.08,
              seed: 5,
            ),
            Paint()..color = const Color(0xFFEAD9F8),
          );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: _waveRoom),
        child: child,
      ),
    ),
  );
}

/// 사진 아래쪽을 물결로 덮는 흰 띠.
class WaveEdge extends StatelessWidget {
  const WaveEdge({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(
    size: Size(double.infinity, 24),
    painter: _WaveEdgePainter(),
  );
}

class _WaveEdgePainter extends CustomPainter {
  const _WaveEdgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.45)
        ..cubicTo(w * 0.15, -h * 0.35, w * 0.27, h, w * 0.46, h * 0.55)
        ..cubicTo(w * 0.64, h * 0.1, w * 0.78, -h * 0.4, w, h * 0.4)
        // 사진과의 이음매가 보이지 않게 조금 넘겨 그린다
        ..lineTo(w, h + 1)
        ..lineTo(0, h + 1)
        ..close(),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_WaveEdgePainter old) => false;
}
