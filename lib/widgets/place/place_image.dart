import 'package:flutter/material.dart';

import '../../models/date_spot.dart';

/// 장소 사진. 사진이 없거나 불러오지 못하면 종류에 맞는 그림을 보여 준다.
class PlaceImage extends StatelessWidget {
  const PlaceImage({super.key, required this.category, this.url});

  final PlaceCategory category;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: const Color(0xFFFFD4E0),
      child: Center(
        child: Icon(switch (category) {
          PlaceCategory.food => Icons.restaurant_rounded,
          PlaceCategory.cafe => Icons.local_cafe_rounded,
          PlaceCategory.sight => Icons.park_rounded,
          PlaceCategory.culture => Icons.palette_rounded,
        }, size: 52, color: Colors.white),
      ),
    );
    final url = this.url;
    if (url == null) return placeholder;
    return Image.network(
      url,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => placeholder,
      loadingBuilder:
          (_, child, progress) => progress == null ? child : placeholder,
    );
  }
}
