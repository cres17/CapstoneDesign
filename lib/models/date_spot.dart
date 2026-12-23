import 'package:xml/xml.dart';

/// 3단계까지 간 상대와 저장된 위치.
class DatePartner {
  const DatePartner({
    required this.id,
    required this.nickname,
    this.latitude,
    this.longitude,
  });

  factory DatePartner.fromJson(Map<String, dynamic> json) => DatePartner(
    id: num.parse('${json['partner_id']}').toInt(),
    nickname: json['nickname'] as String? ?? '상대방',
    latitude: double.tryParse('${json['latitude']}'),
    longitude: double.tryParse('${json['longitude']}'),
  );

  final int id;
  final String nickname;
  final double? latitude;
  final double? longitude;

  /// 위치를 모르면 두 사람의 가운데를 찾을 수 없다.
  bool get hasLocation => latitude != null && longitude != null;
}

/// 데이트 장소의 종류. [type]은 TourAPI의 콘텐츠 종류 번호이고, 음식점과 카페는 번호가 같다.
enum PlaceCategory {
  food('맛집', 39),
  cafe('카페', 39),
  sight('볼거리', 12),
  culture('전시·문화', 14);

  const PlaceCategory(this.label, this.type);

  final String label;
  final int type;
}

class DateSpot {
  const DateSpot({
    required this.title,
    required this.address,
    this.id,
    this.category = PlaceCategory.food,
    this.food,
    this.imageUrl,
    this.latitude,
    this.longitude,
    this.distanceKm,
  });

  /// 채팅에 공유된 장소. 형식이 다르면 null이다.
  static DateSpot? fromShared(dynamic json) {
    if (json is! Map || json['title'] is! String) return null;
    final title = json['title'] as String;
    final type = json['type'];
    return DateSpot(
      id: json['id'] as String?,
      title: title,
      address: json['address'] as String? ?? '',
      category: _categoryOf(type is int ? type : 39, null, title),
      imageUrl: json['image'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  /// 상세 정보를 부르는 번호. 없으면 상세 화면에서 이름과 주소만 보여 준다.
  final String? id;
  final PlaceCategory category;

  /// 한식, 양식처럼 [foods] 중 하나. 알 수 없거나 음식점이 아니면 null
  final String? food;
  final String title;
  final String address;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;

  /// 두 사람의 가운데에서 떨어진 거리
  final double? distanceKm;

  String get label => food ?? category.label;

  /// 500m, 1.2km
  String? get distanceLabel => switch (distanceKm) {
    null => null,
    final double km when km < 1 => '${(km * 20).round().clamp(1, 19) * 50}m',
    final double km => '${km.toStringAsFixed(1)}km',
  };

  static const foods = ['한식', '양식', '일식', '중식'];

  // TourAPI의 음식 분류 코드
  static const _foodCodes = {
    'A05020100': '한식',
    'A05020200': '양식',
    'A05020300': '일식',
    'A05020400': '중식',
  };

  static final _cafeName = RegExp(
    '카페|커피|베이커리|디저트|찻집|다방|로스터|cafe|coffee|bakery',
    caseSensitive: false,
  );

  static PlaceCategory _categoryOf(int type, String? code, String title) =>
      switch (type) {
        12 => PlaceCategory.sight,
        14 => PlaceCategory.culture,
        // 분류 코드가 없거나 음식점으로 등록된 카페는 이름으로 가린다
        _ when code == 'A05020900' || _cafeName.hasMatch(title) =>
          PlaceCategory.cafe,
        _ => PlaceCategory.food,
      };

  /// 카카오맵의 공식 바로가기 주소. 좌표가 없으면 이름과 주소로 검색한다.
  Uri get mapUri {
    final name = title.replaceAll(RegExp('[,/]'), ' ');
    return latitude != null && longitude != null
        ? Uri(
          scheme: 'https',
          host: 'map.kakao.com',
          pathSegments: ['link', 'map', '$name,$latitude,$longitude'],
        )
        : Uri(
          scheme: 'https',
          host: 'map.kakao.com',
          pathSegments: ['link', 'search', '$name $address'.trim()],
        );
  }

  /// TourAPI 응답(XML)에서 장소를 꺼낸다. 오류 응답이면 [FormatException].
  static List<DateSpot> parse(String body) {
    final document = XmlDocument.parse(body);
    String? text(XmlNode node, String name) {
      final value = node.getElement(name)?.innerText.trim();
      return value == null || value.isEmpty ? null : value;
    }

    final code = document.findAllElements('resultCode').firstOrNull?.innerText;
    if (code != '0000') throw FormatException('TourAPI 오류: $code');
    DateSpot spot(XmlNode item, String title) {
      final code = text(item, 'cat3');
      final category = _categoryOf(
        int.tryParse(text(item, 'contenttypeid') ?? '') ?? 39,
        code,
        title,
      );
      final meters = double.tryParse(text(item, 'dist') ?? '');
      return DateSpot(
        id: text(item, 'contentid'),
        category: category,
        food: category == PlaceCategory.food ? _foodCodes[code] : null,
        distanceKm: meters == null ? null : meters / 1000,
        title: title,
        address: [
          text(item, 'addr1'),
          text(item, 'addr2'),
        ].whereType<String>().join(' '),
        imageUrl: text(
          item,
          'firstimage',
        )?.replaceFirst('http://', 'https://'),
        latitude: double.tryParse(text(item, 'mapy') ?? ''),
        longitude: double.tryParse(text(item, 'mapx') ?? ''),
      );
    }

    return [
      for (final item in document.findAllElements('item'))
        if (text(item, 'title') case final title?) spot(item, title),
    ];
  }
}

/// 장소 상세 화면에 보여 줄 정보. 알 수 없는 항목은 빈 글이다.
class PlaceDetail {
  const PlaceDetail({
    required this.overview,
    required this.address,
    required this.hours,
    required this.closed,
    required this.menu,
    required this.fee,
    required this.tel,
    required this.images,
  });

  factory PlaceDetail.fromJson(dynamic json) {
    if (json is! Map) throw const FormatException('장소 상세 형식이 다릅니다');
    String text(String key) => json[key] as String? ?? '';
    return PlaceDetail(
      overview: text('overview'),
      address: text('address'),
      hours: text('hours'),
      closed: text('closed'),
      menu: text('menu'),
      fee: text('fee'),
      tel: text('tel'),
      images: (json['images'] as List? ?? const []).whereType<String>().toList(),
    );
  }

  final String overview;
  final String address;
  final String hours;
  final String closed;
  final String menu;
  final String fee;
  final String tel;
  final List<String> images;
}
