import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../models/date_spot.dart';
import 'partner_avatar.dart';
import 'soft/soft_motion.dart';
import 'soft_sheet.dart';

/// 함께 갈 상대를 얼굴로 고르는 줄. 상대가 많으면 옆으로 넘긴다.
class PartnerStrip extends StatelessWidget {
  const PartnerStrip({
    super.key,
    required this.partners,
    required this.selected,
    required this.onSelect,
  });

  final List<DatePartner> partners;
  final DatePartner selected;

  /// null이면 고를 수 없다.
  final ValueChanged<DatePartner>? onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text('누구와 만날까요?', style: text.titleSmall),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final partner in partners)
                _PartnerFace(
                  partner: partner,
                  selected: partner.id == selected.id,
                  onTap: onSelect == null ? null : () => onSelect!(partner),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PartnerFace extends StatelessWidget {
  const _PartnerFace({
    required this.partner,
    required this.selected,
    required this.onTap,
  });

  final DatePartner partner;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Squish(
        scale: onTap == null ? 1 : 0.95,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: SizedBox(
            width: 86,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration:
                        MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? AppColors.primary : Colors.transparent,
                    ),
                    child: ProfileAvatar(userId: partner.id, size: 58),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    partner.nickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: selected ? AppColors.deepPurple : null,
                      fontWeight: selected ? FontWeight.w700 : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 장소를 보는 중에 다른 상대로 바꾼다. 그대로 닫으면 null이다.
Future<DatePartner?> showPartnerSheet(
  BuildContext context, {
  required List<DatePartner> partners,
  required DatePartner selected,
}) => showSoftSheet<DatePartner>(
  context,
  builder: (context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '누구와 갈 곳을 찾을까요?',
          textAlign: TextAlign.center,
          style: text.titleLarge?.copyWith(fontSize: 22),
        ),
        const SizedBox(height: 12),
        for (final partner in partners)
          MergeSemantics(
            child: Semantics(
              selected: partner.id == selected.id,
              child: Material(
                color:
                    partner.id == selected.id
                        ? AppColors.lavender
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.pop(context, partner),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        ProfileAvatar(userId: partner.id, size: 50),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(partner.nickname, style: text.titleMedium),
                        ),
                        if (partner.id == selected.id)
                          Text(
                            '보는 중',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  },
);

/// 누구와 갈 곳인지 알리는 작은 표시.
class PartnerChip extends StatelessWidget {
  const PartnerChip({super.key, required this.id, required this.nickname});

  final int id;
  final String nickname;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 7, 16, 7),
    decoration: BoxDecoration(
      color: AppColors.lavender,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProfileAvatar(userId: id, size: 34),
        const SizedBox(width: 9),
        Flexible(
          child: Text(
            '$nickname님과 갈 곳',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      ],
    ),
  );
}
