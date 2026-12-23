import 'dart:io';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../services/api_auth.dart';
import 'soft/soft_shapes.dart';

String profilePhotoUrl(int userId) =>
    '${AppConfig.serverUrl}/user-profile/$userId';

/// 조약돌 안의 눈가리개를 한 사람. 나는 보라, 상대는 분홍이다.
class PersonBadge extends StatelessWidget {
  const PersonBadge({super.key, required this.size, required this.isMe});

  final double size;
  final bool isMe;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _PersonBadgePainter(isMe),
  );
}

class _PersonBadgePainter extends CustomPainter {
  const _PersonBadgePainter(this.isMe);

  final bool isMe;

  @override
  void paint(Canvas canvas, Size size) {
    final pebble = _pebble(size, isMe ? 1 : 3);
    canvas
      ..drawPath(
        pebble,
        Paint()
          ..color = isMe ? const Color(0xFFE4D0F5) : const Color(0xFFFFD0DC),
      )
      ..save()
      ..clipPath(pebble);
    paintPerson(
      canvas,
      Offset(size.width / 2, size.height * 0.13),
      size.width / 100,
      isMe: isMe,
      facesRight: isMe,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PersonBadgePainter old) => old.isMe != isMe;
}

Path _pebble(Size size, double seed) => blobPath(
  size.center(Offset.zero),
  size.width * 0.465,
  size.height * 0.465,
  0,
  wobble: 0.045,
  seed: seed,
);

class _PebbleClipper extends CustomClipper<Path> {
  const _PebbleClipper(this.seed);

  final double seed;

  @override
  Path getClip(Size size) => _pebble(size, seed);

  @override
  bool shouldReclip(_PebbleClipper old) => old.seed != seed;
}

/// 조약돌 모양 프로필. 사진이 없으면 눈가리개를 한 사람이고, 사진을 불러오면 그 위로 드러난다.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.userId,
    this.file,
    this.size = 60,
    this.isMe = false,
  });

  /// 서버에서 불러올 사용자. null이면 사진을 요청하지 않는다.
  final int? userId;

  /// 이 기기에 있는 사진. 있으면 먼저 쓴다.
  final File? file;
  final double size;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    Widget onError(BuildContext _, Object _, StackTrace? _) =>
        const SizedBox.shrink();
    Widget reveal(BuildContext context, Widget child, int? frame, bool ready) =>
        ready || MediaQuery.disableAnimationsOf(context)
            ? child
            : AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 450),
              child: child,
            );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PersonBadge(size: size, isMe: isMe),
          if (file != null || userId != null)
            ClipPath(
              clipper: _PebbleClipper(isMe ? 1 : 3),
              child:
                  file != null
                      ? Image.file(
                        file!,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        frameBuilder: reveal,
                        errorBuilder: onError,
                      )
                      : Image.network(
                        profilePhotoUrl(userId!),
                        headers: ApiAuth.imageHeaders(),
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        frameBuilder: reveal,
                        errorBuilder: onError,
                      ),
            ),
        ],
      ),
    );
  }
}

/// 크게 보는 프로필 사진.
class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({super.key, required this.userId});

  final int userId;

  @override
  Widget build(BuildContext context) => Image.network(
    profilePhotoUrl(userId),
    headers: ApiAuth.imageHeaders(),
    fit: BoxFit.cover,
    semanticLabel: '상대방 프로필 사진',
    errorBuilder:
        (_, _, _) => const Padding(
          padding: EdgeInsets.all(48),
          child: Text('사진을 불러오지 못했어요.'),
        ),
  );
}
