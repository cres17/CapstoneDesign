import 'package:capstone_porj/models/analysis_summary.dart';
import 'package:capstone_porj/models/chat.dart';
import 'package:capstone_porj/models/date_spot.dart';
import 'package:capstone_porj/models/relationship.dart';
import 'package:capstone_porj/utils/date_label.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Relationship', () {
    Relationship at(int step, {int my = 0, int partner = 0}) => Relationship(
      partnerId: 2,
      step: step,
      count: 1,
      myAgree: my,
      partnerAgree: partner,
    );

    test('답할 차례일 때만 버튼이 있다', () {
      expect(at(1).answerLabel, '사진 공개에 답하기');
      expect(at(1, partner: 1).answerLabel, '사진 공개에 답하기');
      expect(at(1, my: 1).answerLabel, isNull);
      // 사진 공개에 동의한 기록(1)은 데이트 동의(2)가 아니다
      expect(at(2, my: 1, partner: 1).answerLabel, '데이트에 답하기');
      expect(at(2, my: 2, partner: 1).answerLabel, isNull);
      expect(at(3, my: 2, partner: 2).answerLabel, isNull);
    });

    test('상대가 먼저 동의했는지와 기다리는 중인지를 구분한다', () {
      expect(at(1, partner: 1).guide, '상대방이 먼저 사진 공개에 동의했어요.');
      expect(at(2, my: 2, partner: 1).guide, contains('답을 기다리고'));
      expect(at(2, my: 1, partner: 1).partnerAgreed, isFalse);
    });
  });

  group('AnalysisSummary', () {
    test('대화에 실제로 있는 문장만 인용한다', () {
      AnalysisSummary parse(String quote) => AnalysisSummary.parse({
        '주제탐색': {
          'A': {'대표 발화': quote, '잘 드러난 부분': '좋음'},
        },
      }, conversation: 'A: 저도 한강 런닝 좋아해요.\nB: 정말요?');
      String? quoteOf(String quote) =>
          parse(quote).topics.single.speakers.single.quote;
      expect(quoteOf('“저도 한강 런닝 좋아해요.”'), '저도 한강 런닝 좋아해요.');
      expect(quoteOf('저도  한강 런닝 좋아해요'), '저도  한강 런닝 좋아해요');
      expect(quoteOf('저는 수영을 좋아해요.'), isNull);
      expect(quoteOf(''), isNull);
    });

    test('형식이 다른 결과도 읽을 수 있는 부분만 쓴다', () {
      expect(AnalysisSummary.parse(null).topics, isEmpty);
      expect(AnalysisSummary.parse('깨진 결과').topics, isEmpty);
      final partial = AnalysisSummary.parse(
        '{"주제탐색": {"A": {"잘 드러난 부분": "좋음"}, "B": "없음"}, "자아노출": "없음"}',
      );
      expect(partial.topics.single.speakers.single.good, '좋음');
      expect(partial.topics.single.speakers.single.lacking, isEmpty);
    });
  });

  group('DateSpot', () {
    test('좌표가 없으면 이름과 주소로 찾는다', () {
      const spot = DateSpot(title: '국수, 한 그릇', address: '서울 광진구');
      expect(spot.mapUri.pathSegments, ['link', 'search', '국수  한 그릇 서울 광진구']);
    });

    test('종류, 음식, 거리를 읽고 카페는 분류나 이름으로 가린다', () {
      DateSpot parse(String fields) =>
          DateSpot.parse(
            '<response><header><resultCode>0000</resultCode></header>'
            '<body><items><item>$fields</item></items></body></response>',
          ).single;
      final korean = parse(
        '<title>솥밥집</title><contentid>1</contentid>'
        '<contenttypeid>39</contenttypeid><cat3>A05020100</cat3>'
        '<dist>1234.5</dist>',
      );
      expect((korean.id, korean.label), ('1', '한식'));
      expect(korean.distanceLabel, '1.2km');
      expect(
        parse('<title>온도</title><cat3>A05020900</cat3>').category,
        PlaceCategory.cafe,
      );
      // 분류 코드는 없어질 예정이라 없어도 읽는다
      final cafe = parse('<title>언덕 커피</title><dist>30</dist>');
      expect((cafe.category, cafe.distanceLabel), (PlaceCategory.cafe, '50m'));
      expect(parse('<title>식당</title>').label, '맛집');
      final museum = parse(
        '<title>미술관 카페거리</title><contenttypeid>14</contenttypeid>',
      );
      expect(museum.category, PlaceCategory.culture);
      expect(museum.distanceLabel, isNull);
    });

    test('채팅으로 받은 장소의 형식이 다르면 글로 보여 준다', () {
      expect(DateSpot.fromShared(null), isNull);
      expect(DateSpot.fromShared({'title': 3}), isNull);
      expect(DateSpot.fromShared('장소'), isNull);
    });

    test('TourAPI 오류 응답은 빈 목록으로 숨기지 않는다', () {
      expect(
        () => DateSpot.parse(
          '<response><header><resultCode>22</resultCode></header></response>',
        ),
        throwsFormatException,
      );
    });
  });

  test('목록을 읽는 사이에 온 메시지를 잃지도, 두 번 보여 주지도 않는다', () {
    ChatMessage message(int id) =>
        ChatMessage(id: id, senderId: 2, text: '$id');
    List<int?> ids(List<int> loaded, List<int> shown) => [
      for (final message in withArrived(
        loaded.map(message).toList(),
        shown.map(message).toList(),
      ))
        message.id,
    ];
    expect(ids([1, 2], [3]), [1, 2, 3]);
    expect(ids([1, 2, 3], [2, 3, 4]), [1, 2, 3, 4]);
    expect(ids([], [1]), [1]);
    expect(ids([1, 2], []), [1, 2]);
  });

  test('날짜는 올해면 월·일만, 시각은 오전·오후로 적는다', () {
    final now = DateTime(2027, 1, 2);
    expect(dayLabel(DateTime(2027, 1, 1), now: now), '1월 1일');
    expect(dayLabel(DateTime(2026, 12, 31), now: now), '2026년 12월 31일');
    expect(clockLabel(DateTime(2026, 12, 23, 0, 5)), '오전 12:05');
    expect(clockLabel(DateTime(2026, 12, 23, 12)), '오후 12:00');
    expect(
      momentLabel(DateTime(2027, 1, 1, 21, 4), now: now),
      '1월 1일 오후 9:04',
    );
    expect(momentLabel(null), '');
    expect(recentLabel(DateTime(2027, 1, 2, 9), now: now), '오전 9:00');
    expect(recentLabel(DateTime(2027, 1, 1, 9), now: now), '1월 1일');
  });
}
