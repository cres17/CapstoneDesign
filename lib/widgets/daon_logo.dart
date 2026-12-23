import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../constants/app_colors.dart';

/// 보라 바탕에 놓는 로고와 이름.
class DaonLogo extends StatelessWidget {
  const DaonLogo({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/brand/daon-logo-on-purple.svg',
    width: width,
    height: width * 889 / 751,
    semanticsLabel: 'Daon',
  );
}

/// 보라색 원 안의 로고.
class DaonBadge extends StatelessWidget {
  const DaonBadge({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.primary,
    ),
    child: SvgPicture.asset(
      'assets/brand/daon-mark-on-purple.svg',
      excludeFromSemantics: true,
    ),
  );
}

