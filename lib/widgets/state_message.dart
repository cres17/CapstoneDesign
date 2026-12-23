import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'soft/soft_motion.dart';
import 'soft/soft_shapes.dart';

/// 목록이 비었거나 불러오지 못했을 때, 이유와 다음에 할 일을 알려 준다.
class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  /// 불러오기에 실패했을 때.
  const StateMessage.error({
    super.key,
    required String message,
    required VoidCallback onRetry,
  }) : icon = Icons.wifi_off_rounded,
       title = '불러오지 못했어요',
       description = message,
       actionLabel = '다시 시도',
       onAction = onRetry;

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SoftCanvas(
              size: const Size(132, 116),
              onPaint:
                  (canvas, size, t) => canvas
                    ..drawPath(
                      blobPath(const Offset(92, 34), 30, 26, t, seed: 3),
                      Paint()..color = const Color(0xFFFFE1EA),
                    )
                    ..drawPath(
                      blobPath(size.center(Offset.zero), 52, 48, t, seed: 1),
                      Paint()..color = Colors.white,
                    ),
              child: SizedBox(
                width: 132,
                height: 116,
                child: Icon(icon, size: 42, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: 20),
            Text(title, style: text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.sub),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
