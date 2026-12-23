import 'date_spot.dart';

enum PlaceOrder {
  near('가까운 순'),
  name('이름 순');

  const PlaceOrder(this.label);

  final String label;
}

/// 추천받은 장소를 고르는 조건.
class PlaceFilter {
  const PlaceFilter({
    this.category = PlaceCategory.food,
    this.food,
    this.maxKm = widest,
    this.order = PlaceOrder.near,
    this.query = '',
  });

  static const distances = [1, 3, 5];

  /// 서버가 찾는 범위와 같다.
  static const widest = 5;

  final PlaceCategory category;

  /// [DateSpot.foods] 중 하나. null이면 모두
  final String? food;
  final int maxKm;
  final PlaceOrder order;
  final String query;

  /// 필터 창에서 기본값과 달라진 조건 수
  int get changes =>
      (food != null ? 1 : 0) +
      (maxKm != widest ? 1 : 0) +
      (order != PlaceOrder.near ? 1 : 0);

  PlaceFilter withQuery(String query) => PlaceFilter(
    category: category,
    food: food,
    maxKm: maxKm,
    order: order,
    query: query,
  );

  /// 종류를 바꾸면 음식 조건은 의미가 없어 지운다.
  PlaceFilter withCategory(PlaceCategory category) => PlaceFilter(
    category: category,
    maxKm: maxKm,
    order: order,
    query: query,
  );

  PlaceFilter withFood(String? food) => PlaceFilter(
    category: category,
    food: food,
    maxKm: maxKm,
    order: order,
    query: query,
  );

  PlaceFilter withMaxKm(int maxKm) => PlaceFilter(
    category: category,
    food: food,
    maxKm: maxKm,
    order: order,
    query: query,
  );

  PlaceFilter withOrder(PlaceOrder order) => PlaceFilter(
    category: category,
    food: food,
    maxKm: maxKm,
    order: order,
    query: query,
  );

  /// 종류만 남기고 나머지 조건을 지운다.
  PlaceFilter cleared() => PlaceFilter(category: category);

  static String _searchable(String text) =>
      text.replaceAll(RegExp(r'\s'), '').toLowerCase();

  List<DateSpot> apply(List<DateSpot> spots) {
    final query = _searchable(this.query);
    final found =
        spots
            .where(
              (spot) =>
                  spot.category == category &&
                  (food == null || spot.food == food) &&
                  (spot.distanceKm ?? 0) <= maxKm &&
                  _searchable(
                    '${spot.title} ${spot.address} ${spot.label}',
                  ).contains(query),
            )
            .toList();
    return found..sort(
      (a, b) => switch (order) {
        PlaceOrder.near => (a.distanceKm ?? double.infinity).compareTo(
          b.distanceKm ?? double.infinity,
        ),
        PlaceOrder.name => a.title.compareTo(b.title),
      },
    );
  }
}
