import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// 되돌릴 수 없는 일을 하기 전에 확인한다. 바깥을 눌러 닫으면 취소다.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  String action = '지우기',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('취소'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
  );
  return confirmed ?? false;
}
