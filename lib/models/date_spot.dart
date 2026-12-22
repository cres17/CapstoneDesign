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
}

class DateSpot {
  const DateSpot({
    required this.title,
    required this.address,
    this.imageUrl,
    this.latitude,
    this.longitude,
  });

  final String title;
  final String address;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;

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
    return [
      for (final item in document.findAllElements('item'))
        if (text(item, 'title') case final title?)
          DateSpot(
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
          ),
    ];
  }
}
