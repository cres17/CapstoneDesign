import 'dart:io';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../services/api_auth.dart';
import 'soft/soft_shapes.dart';

String profilePhotoUrl(int userId) =>
    '${AppConfig.serverUrl}/user-profile/$userId';

/// 이 기기에 있는 사진을 먼저 쓰고, 없으면 서버에서 받는다. 둘 다 없으면 null이다.
ImageProvider? profileImage({int? userId, File? file}) {
  if (file != null) return FileImage(file);
  if (userId == null) return null;
  return NetworkImage(
    profilePhotoUrl(userId),
    headers: ApiAuth.imageHeaders(),
  );
}

/// 조약돌 안의 사람. 나는 보라, 상대는 분홍이다. [veil]은 눈가리개가 가린 정도다.
class PersonBadge extends StatelessWidget {
  const PersonBadge({
    super.key,
    required this.size,
    required this.isMe,
    this.veil = 1,
  });

  final double size;
  final bool isMe;
  final double veil;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _PersonBadgePainter(isMe, veil),
  );
}

class _PersonBadgePainter extends CustomPainter {
  const _PersonBadgePainter(this.isMe, this.veil);

  final bool isMe;
  final double veil;

  @override
  void paint(Canvas canvas, Size size) {
    final pebble = _pebble(size, isMe);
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
      veil: veil,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PersonBadgePainter old) =>
      old.isMe != isMe || old.veil != veil;
}

Path _pebble(Size size, bool isMe) => blobPath(
  size.center(Offset.zero),
  size.width * 0.465,
  size.height * 0.465,
  0,
  wobble: 0.045,
  seed: isMe ? 1 : 3,
);

/// 프로필의 조약돌 모양. [shown]이 1보다 작으면 가운데부터 그만큼만 원으로 남긴다.
class PebbleClipper extends CustomClipper<Path> {
  const PebbleClipper({required this.isMe, this.shown = 1});

  final bool isMe;
  final double shown;

  @override
  Path getClip(Size size) {
    final pebble = _pebble(size, isMe);
    if (shown >= 1) return pebble;
    return Path.combine(
      PathOperation.intersect,
      pebble,
      Path()..addOval(
        Rect.fromCircle(
          center: size.center(Offset.zero),
          radius: size.width * 0.6 * shown,
        ),
      ),
    );
  }

  @override
  bool shouldReclip(PebbleClipper old) =>
      old.isMe != isMe || old.shown != shown;
}

/// 조약돌 모양 프로필. 사진이 없으면 그림 속 사람이고, 사진을 불러오면 그 위로 드러난다.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.userId,
    this.file,
    this.size = 60,
    this.isMe = false,
    this.veil = 1,
    this.shown = 1,
  });

  /// 서버에서 불러올 사용자. null이면 사진을 요청하지 않는다.
  final int? userId;

  /// 이 기기에 있는 사진. 있으면 먼저 쓴다.
  final File? file;
  final double size;
  final bool isMe;

  /// 그림 속 사람의 눈가리개가 가린 정도
  final double veil;

  /// 사진이 드러난 정도. 0이면 사진을 요청하지도 않는다.
  final double shown;

  @override
  Widget build(BuildContext context) {
    final photo = shown > 0 ? profileImage(userId: userId, file: file) : null;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PersonBadge(size: size, isMe: isMe, veil: veil),
          if (photo != null)
            ClipPath(
              clipper: PebbleClipper(isMe: isMe, shown: shown),
              child: Image(
                image: photo,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                frameBuilder:
                    (context, child, frame, ready) =>
                        ready || MediaQuery.disableAnimationsOf(context)
                            ? child
                            : AnimatedOpacity(
                              opacity: frame == null ? 0 : 1,
                              duration: const Duration(milliseconds: 450),
                              child: child,
                            ),
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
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
  Widget build(BuildContext context) => Image(
    image: profileImage(userId: userId)!,
    fit: BoxFit.cover,
    semanticLabel: '상대방 프로필 사진',
    errorBuilder:
        (_, _, _) => const Padding(
          padding: EdgeInsets.all(48),
          child: Text('사진을 불러오지 못했어요.'),
        ),
  );
}
