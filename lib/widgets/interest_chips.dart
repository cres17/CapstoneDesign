import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

const List<String> interestList = [
  '영화/드라마 감상',
  '음악 감상',
  '독서',
  '운동/스포츠',
  '여행',
  '요리/베이킹',
  '게임',
  '사진/영상 촬영',
  '미술/공예',
  '패션/뷰티',
  'IT/테크',
  '자동차/오토바이',
  '반려동물',
  '자기계발/공부',
  '봉사활동',
  '투자/재테크',
  '건강/피트니스',
  '맛집 탐방',
  '춤/댄스',
  '가드닝/식물 키우기',
];

/// 서버에는 1부터 세는 번호를 쉼표로 이어 저장한다.
String encodeInterests(Set<int> selected) =>
    (selected.toList()..sort()).map((index) => index + 1).join(',');

Set<int> decodeInterests(String? saved) => {
  for (final part in (saved ?? '').split(','))
    if (int.tryParse(part.trim()) case final int number
        when number >= 1 && number <= interestList.length)
      number - 1,
};

class InterestChips extends StatelessWidget {
  const InterestChips({
    super.key,
    required this.selected,
    required this.onChanged,
    this.onLavender = true,
  });

  final Set<int> selected;
  final void Function(int index, bool selected) onChanged;

  /// 연보라 바탕 위인지. 흰 창 위에서는 칩을 연보라로 칠한다.
  final bool onLavender;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (index, interest) in interestList.indexed)
        FilterChip(
          label: Text(interest),
          labelStyle: TextStyle(
            fontSize: 14.5,
            fontWeight:
                selected.contains(index) ? FontWeight.w700 : FontWeight.w400,
            color: selected.contains(index) ? Colors.white : AppColors.ink,
          ),
          color:
              onLavender || selected.contains(index)
                  ? null
                  : const WidgetStatePropertyAll(AppColors.lavender),
          selected: selected.contains(index),
          onSelected: (value) => onChanged(index, value),
        ),
    ],
  );
}
