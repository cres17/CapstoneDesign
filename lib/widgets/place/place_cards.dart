import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/date_spot.dart';
import '../soft/soft_motion.dart';
import '../soft/soft_panel.dart';
import '../soft_card.dart';
import '../tag.dart';
import 'place_image.dart';

/// 종류와 두 사람의 가운데에서 떨어진 거리.
class PlaceTags extends StatelessWidget {
  const PlaceTags({super.key, required this.spot});

  final DateSpot spot;

  @override
  Widget build(BuildContext context) {
    final distance = spot.distanceLabel;
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [Tag(spot.label), if (distance != null) Tag('가운데에서 $distance')],
    );
  }
}

/// 추천 목록의 장소. 누르면 상세 화면으로 간다.
class DatePlaceCard extends StatelessWidget {
  const DatePlaceCard({super.key, required this.spot, required this.onTap});

  final DateSpot spot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 350 / 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PlaceImage(category: spot.category, url: spot.imageUrl),
                const Align(
                  alignment: Alignment.bottomCenter,
                  child: WaveEdge(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  spot.title,
                  style: text.titleLarge?.copyWith(fontSize: 21),
                ),
                if (spot.address.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(spot.address, style: text.bodySmall),
                ],
                const SizedBox(height: 12),
                PlaceTags(spot: spot),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 공유하기 전에 무엇을 보내는지 보여 주는 작은 카드.
class PlaceSummary extends StatelessWidget {
  const PlaceSummary({super.key, required this.spot});

  final DateSpot spot;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.lavender,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 74,
              height: 62,
              child: PlaceImage(category: spot.category, url: spot.imageUrl),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(spot.title, style: text.titleSmall),
                if (spot.address.isNotEmpty)
                  Text(
                    spot.address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(fontSize: 13.5),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 채팅에 공유한 장소. 나는 보라, 상대는 분홍 테두리다.
class PlaceMessage extends StatelessWidget {
  const PlaceMessage({
    super.key,
    required this.spot,
    required this.isMine,
    this.first = true,
    this.onTap,
  });

  final DateSpot spot;
  final bool isMine;

  /// 이어지는 메시지면 false. 말풍선과 같은 규칙으로 모서리를 둥글게 한다.
  final bool first;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const round = Radius.circular(22);
    final corner = first ? const Radius.circular(6) : round;
    return Squish(
      scale: onTap == null ? 1 : 0.97,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: isMine ? const Color(0xFFD9BDF0) : const Color(0xFFFFC9D6),
              width: 2,
            ),
            borderRadius: BorderRadius.only(
              topLeft: isMine ? round : corner,
              topRight: isMine ? corner : round,
              bottomLeft: round,
              bottomRight: round,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 124,
                  child: PlaceImage(
                    category: spot.category,
                    url: spot.imageUrl,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(spot.title, style: text.titleSmall),
                      if (spot.address.isNotEmpty)
                        Text(
                          spot.address,
                          style: text.bodySmall?.copyWith(fontSize: 13.5),
                        ),
                      const SizedBox(height: 7),
                      const Text(
                        '자세히 보기',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
