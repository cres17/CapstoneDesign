import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// 나는 오른쪽 보라, 상대는 왼쪽 분홍 말풍선.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble(
    this.text, {
    super.key,
    required this.isMine,
    this.first = true,
    this.maxLines,
  });

  final String text;
  final bool isMine;

  /// 이어지는 말풍선이면 false. 꼬리 쪽 모서리를 둥글게 한다.
  final bool first;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    const round = Radius.circular(20);
    final corner = first ? const Radius.circular(6) : round;
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.72,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: isMine ? AppColors.primary : AppColors.bubble,
        borderRadius: BorderRadius.only(
          topLeft: isMine ? round : corner,
          topRight: isMine ? corner : round,
          bottomLeft: round,
          bottomRight: round,
        ),
      ),
      child: Text(
        text,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 16,
          height: 1.45,
          color: isMine ? Colors.white : AppColors.ink,
        ),
      ),
    );
  }
}
