import 'package:flutter/material.dart';

/// 이름표가 항상 위에 보이는 입력칸.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
            // 화면 읽기에서는 입력칸이 이름을 함께 읽는다
            child: ExcludeSemantics(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Semantics(label: label, child: child),
        ],
      ),
    );
  }
}
