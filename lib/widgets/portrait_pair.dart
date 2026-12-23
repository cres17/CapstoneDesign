import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/auth_service.dart';
import 'partner_avatar.dart';
import 'soft/soft_shapes.dart';

/// 한 사람의 얼굴이 얼마나 드러났는지.
class Portrait {
  const Portrait({this.veil = 1, this.shown = 0, this.scale = 1});

  /// 눈가리개가 풀린 다음 사진이 원으로 퍼지며 드러난다. [seconds]는 시작한 뒤 지난 시간이다.
  factory Portrait.opening(double seconds) {
    final photo = seconds - opens;
    return Portrait(
      veil: 1 - (seconds / 0.5).clamp(0.0, 1.0),
      shown: Curves.easeOutCubic.transform((photo / 0.5).clamp(0.0, 1.0)),
      scale: 1 + 0.07 * math.sin(math.pi * (photo / 0.4).clamp(0.0, 1.0)),
    );
  }

  /// 눈가리개가 풀리기 시작해 사진이 드러나기까지 걸리는 시간
  static const opens = 0.45;

  static const hidden = Portrait();
  static const open = Portrait(veil: 0, shown: 1);

  final double veil;
  final double shown;
  final double scale;
}

/// 나와 상대의 얼굴을 나란히 보여 주는 그림. 스스로 움직이지 않는다.
class PortraitPair extends StatelessWidget {
  const PortraitPair({
    super.key,
    required this.me,
    required this.partnerId,
    required this.partnerName,
    this.mine = Portrait.hidden,
    this.theirs = Portrait.hidden,
    this.closer = 0,
    this.foreground,
  });

  static const size = Size(380, 262);

  /// 두 얼굴 사이의 가운데
  static const middle = Offset(190, 122);

  static const _portrait = 168.0;

  final MyPhoto me;
  final int partnerId;
  final String partnerName;
  final Portrait mine;
  final Portrait theirs;

  /// 서로에게 다가간 거리
  final double closer;
  final CustomPainter? foreground;

  Widget _buildPerson(Portrait portrait, {required bool isMe}) {
    const outline = 5.0;
    final x = middle.dx + (isMe ? -1 : 1) * (86 - closer);
    return Positioned(
      left: x - _portrait / 2 - outline,
      top: middle.dy - _portrait / 2 - outline,
      width: _portrait + outline * 2,
      child: Column(
        children: [
          Transform.scale(
            scale: portrait.scale,
            child: ClipPath(
              clipper: PebbleClipper(isMe: isMe),
              child: ColoredBox(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(outline),
                  child: ProfileAvatar(
                    userId: isMe ? me.userId : partnerId,
                    file: isMe ? me.file : null,
                    size: _portrait,
                    isMe: isMe,
                    veil: portrait.veil,
                    shown: portrait.shown,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              isMe ? '나' : partnerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: isMe ? AppColors.primary : AppColors.rose,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: CustomPaint(
        painter: const _BackdropPainter(),
        foregroundPainter: foreground,
        child: SizedBox.fromSize(
          size: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _buildPerson(mine, isMe: true),
              _buildPerson(theirs, isMe: false),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    blobPath(
      size.center(Offset.zero),
      size.width * 0.47,
      size.height * 0.48,
      0,
      wobble: 0.05,
      seed: 1,
    ),
    Paint()..color = const Color(0xFFE9D6F8),
  );

  @override
  bool shouldRepaint(_BackdropPainter old) => false;
}
