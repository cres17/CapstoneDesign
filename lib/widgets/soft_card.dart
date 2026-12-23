import 'package:flutter/material.dart';

import 'soft/soft_motion.dart';

/// 연보라 바탕 위에 놓는 흰 카드.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = Colors.white,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: color,
      borderRadius: BorderRadius.circular(30),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
    return onTap == null ? card : Squish(scale: 0.97, child: card);
  }
}

/// 큰 제목이 왼쪽 위에 있는 탭 화면.
class TabPage extends StatelessWidget {
  const TabPage({
    super.key,
    required this.title,
    required this.child,
    this.heading,
    this.trailing,
    this.showBack = false,
  });

  final String title;

  /// 글자만으로 부족할 때 [title] 대신 보여 줄 제목
  final Widget? heading;

  /// 탭이 아니라 다른 화면 위에 열었을 때 뒤로 가는 버튼을 보여 준다.
  final bool showBack;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(showBack ? 10 : 24, 12, 12, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  if (showBack) const BackButton(),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child:
                          heading ??
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
