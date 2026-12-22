import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// 상태나 분류를 짧게 적는 알약 모양 이름표.
class Tag extends StatelessWidget {
  const Tag(
    this.label, {
    super.key,
    this.color = AppColors.deepPurple,
    this.background = AppColors.lavender,
    this.bold = false,
  });

  final String label;
  final Color color;
  final Color background;
  final bool bold;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
    decoration: ShapeDecoration(
      color: background,
      shape: const StadiumBorder(),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 13.5,
        height: 1.35,
        color: color,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
  );
}
