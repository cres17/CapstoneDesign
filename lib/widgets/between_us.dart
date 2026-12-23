import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'dotted_line.dart';
import 'partner_avatar.dart';

/// 점선으로 이어진 나(보라)와 상대(분홍) 사이에 [child]를 놓는다.
class BetweenUs extends StatelessWidget {
  const BetweenUs({
    super.key,
    required this.height,
    required this.lineY,
    required this.child,
  });

  static const _avatar = 54.0;

  final double height;

  /// 점선과 두 사람의 중심 높이
  final double lineY;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: SizedBox(
          height: height,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                left: _avatar / 2,
                right: _avatar / 2,
                top: lineY - 2,
                child: const DottedLine(),
              ),
              Positioned(
                left: 0,
                top: lineY - _avatar / 2,
                child: _person('나', AppColors.primary),
              ),
              Positioned(
                right: 0,
                top: lineY - _avatar / 2,
                child: _person('상대', AppColors.rose),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }

  Widget _person(String label, Color color) => Column(
    children: [
      PersonBadge(size: _avatar, color: color),
      const SizedBox(height: 2),
      Text(
        label,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    ],
  );
}
