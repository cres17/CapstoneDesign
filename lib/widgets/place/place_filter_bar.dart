import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/date_spot.dart';
import '../../models/place_filter.dart';
import '../soft_sheet.dart';

/// 검색칸, 필터 버튼, 종류 고르기.
class PlaceFilterBar extends StatelessWidget {
  const PlaceFilterBar({
    super.key,
    required this.controller,
    required this.filter,
    required this.onChanged,
    required this.countOf,
  });

  final TextEditingController controller;
  final PlaceFilter filter;
  final ValueChanged<PlaceFilter> onChanged;

  /// 조건을 적용했을 때 남는 장소 수
  final int Function(PlaceFilter filter) countOf;

  Future<void> _openFilter(BuildContext context) async {
    final changed = await showSoftSheet<PlaceFilter>(
      context,
      builder: (_) => _FilterSheet(initial: filter, countOf: countOf),
    );
    if (changed != null) onChanged(changed);
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(27),
      borderSide: BorderSide(color: color, width: 1.5),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          textInputAction: TextInputAction.search,
          onChanged: (query) => onChanged(filter.withQuery(query)),
          decoration: InputDecoration(
            hintText: '이름이나 동네로 찾기',
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: AppColors.primary,
            ),
            suffixIcon: Padding(
              padding: const EdgeInsets.all(5),
              child: Badge(
                isLabelVisible: filter.changes > 0,
                label: Text('${filter.changes}'),
                backgroundColor: AppColors.rose,
                child: IconButton(
                  tooltip:
                      filter.changes > 0 ? '필터, ${filter.changes}개 적용 중' : '필터',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.lavender,
                    foregroundColor: AppColors.deepPurple,
                  ),
                  onPressed: () => _openFilter(context),
                  icon: const Icon(Icons.tune_rounded, size: 22),
                ),
              ),
            ),
            enabledBorder: border(Colors.transparent),
            focusedBorder: border(AppColors.primary),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final category in PlaceCategory.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _Choice(
                    label: category.label,
                    selected: filter.category == category,
                    onLavender: true,
                    onTap: () => onChanged(filter.withCategory(category)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLavender = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 연보라 바탕 위인지. 흰 창 위에서는 칩을 연보라로 칠한다.
  final bool onLavender;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    labelStyle: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: selected ? Colors.white : AppColors.deepPurple,
    ),
    color:
        onLavender || selected
            ? null
            : const WidgetStatePropertyAll(AppColors.lavender),
    selected: selected,
    onSelected: (_) => onTap(),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.countOf});

  final PlaceFilter initial;
  final int Function(PlaceFilter filter) countOf;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late PlaceFilter _filter = widget.initial;

  Widget _buildGroup<T>(
    String title,
    List<(T, String)> choices,
    T selected,
    PlaceFilter Function(T value) apply,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, label) in choices)
              _Choice(
                label: label,
                selected: value == selected,
                onTap: () => setState(() => _filter = apply(value)),
              ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('필터', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 16),
      if (_filter.category == PlaceCategory.food)
        _buildGroup<String?>(
          '음식',
          [(null, '전체'), for (final food in DateSpot.foods) (food, food)],
          _filter.food,
          (food) => _filter.withFood(food),
        ),
      _buildGroup<int>(
        '가운데에서 거리',
        [for (final km in PlaceFilter.distances) (km, '${km}km 안')],
        _filter.maxKm,
        (km) => _filter.withMaxKm(km),
      ),
      _buildGroup<PlaceOrder>(
        '순서',
        [for (final order in PlaceOrder.values) (order, order.label)],
        _filter.order,
        (order) => _filter.withOrder(order),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _filter),
        child: Text('${widget.countOf(_filter)}곳 보기'),
      ),
    ],
  );
}
