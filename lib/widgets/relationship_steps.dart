import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'dotted_line.dart';

/// 통화 → 사진 공개 → 데이트 중 어디까지 왔는지. 지난 길은 실선, 남은 길은 점선이다.
class RelationshipSteps extends StatelessWidget {
  const RelationshipSteps({super.key, required this.step});

  static const names = ['통화', '사진 공개', '데이트'];

  /// 지금 단계 (1~3)
  final int step;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '${names.length}단계 중 $step단계, ${names[step - 1]}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 13, 8, 10),
        decoration: BoxDecoration(
          color: AppColors.lavender,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (var i = 0; i < names.length; i++) _stage(i)],
        ),
      ),
    );
  }

  Widget _stage(int index) {
    final done = index < step;
    return Expanded(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: index == 0 ? const SizedBox() : _path(done)),
              _dot(done),
              Expanded(
                child:
                    index == names.length - 1
                        ? const SizedBox()
                        : _path(index + 1 < step),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            names[index],
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              fontWeight:
                  index == step - 1 ? FontWeight.w700 : FontWeight.w400,
              color: done ? AppColors.deepPurple : AppColors.sub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _path(bool done) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child:
        done
            ? Container(height: 3, color: AppColors.primary)
            : const DottedLine(color: Color(0xFFB99AD6)),
  );

  Widget _dot(bool done) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: done ? AppColors.primary : Colors.white,
      border: Border.all(
        color: done ? AppColors.primary : const Color(0xFFB99AD6),
        width: 2,
      ),
    ),
    child:
        done
            ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
            : null,
  );
}
