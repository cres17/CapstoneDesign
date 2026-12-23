import 'dart:io';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../constants/app_colors.dart';
import '../services/api_auth.dart';

String profilePhotoUrl(int userId) =>
    '${AppConfig.serverUrl}/user-profile/$userId';

/// 색으로 구분하는 사람. 나는 보라, 상대는 진한 분홍이다.
class PersonBadge extends StatelessWidget {
  const PersonBadge({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: Icon(Icons.person_rounded, size: size * 0.62, color: Colors.white),
  );
}

/// 원형 프로필. 사진을 아직 볼 수 없거나 불러오지 못하면 사람 그림을 보여 준다.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.userId,
    this.file,
    this.size = 60,
    this.color = AppColors.rose,
  });

  /// 서버에서 불러올 사용자. null이면 사진을 요청하지 않는다.
  final int? userId;

  /// 이 기기에 있는 사진. 있으면 먼저 쓴다.
  final File? file;
  final double size;

  /// 사진이 없을 때의 바탕색
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fallback = PersonBadge(size: size, color: color);
    Widget onError(BuildContext _, Object _, StackTrace? _) => fallback;
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: AppColors.lilac,
        child:
            file != null
                ? Image.file(
                  file!,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: onError,
                )
                : userId != null
                ? Image.network(
                  profilePhotoUrl(userId!),
                  headers: ApiAuth.imageHeaders(),
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: onError,
                )
                : fallback,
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
