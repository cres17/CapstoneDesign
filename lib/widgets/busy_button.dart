import 'package:flutter/material.dart';

import 'soft/soft_motion.dart';

/// 요청하는 동안 진행 표시로 바뀌고 다시 눌리지 않는 버튼.
class BusyButton extends StatelessWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Squish(
      // 눌리지 않는 동안에는 반응도 하지 않는다
      scale: busy || onPressed == null ? 1 : 0.95,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        child:
            busy
                ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    semanticsLabel: '$label 처리 중',
                  ),
                )
                : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 22),
                      const SizedBox(width: 8),
                    ],
                    Flexible(child: Text(label, textAlign: TextAlign.center)),
                  ],
                ),
      ),
    );
  }
}
