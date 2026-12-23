import 'dart:convert';

import 'package:capstone_porj/constants/app_theme.dart';
import 'package:capstone_porj/models/date_spot.dart';
import 'package:capstone_porj/providers/analysis_prediction_provider.dart';
import 'package:capstone_porj/services/analysis_storage_service.dart';
import 'package:capstone_porj/services/daon_api.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

http.Response json(Object? body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

const nicknames = {'2': '민들레', '3': '초여름', '4': '노을'};

Future<Map<String, String>> loadNicknames(Iterable<String> ids) async => {
  for (final id in ids) id: nicknames[id] ?? '상대방',
};

final spotsXml = utf8.encode('''
<response><header><resultCode>0000</resultCode></header><body><items>
<item><contentid>100</contentid><contenttypeid>39</contenttypeid><cat3>A05020100</cat3><dist>412.5</dist><title>성수 작은식당</title><addr1>서울특별시 성동구 서울숲길 00</addr1><mapx>127.04</mapx><mapy>37.54</mapy><firstimage>http://tong.visitkorea.or.kr/a.jpg</firstimage></item>
<item><contentid>101</contentid><contenttypeid>39</contenttypeid><cat3>A05020100</cat3><dist>1630</dist><title>한강 국수</title><addr1>서울특별시 광진구 자양로 00</addr1><addr2>1층</addr2></item>
<item><contentid>102</contentid><contenttypeid>39</contenttypeid><cat3>A05020200</cat3><dist>3480</dist><title>가람 파스타</title><addr1>서울특별시 성동구 연무장길 00</addr1></item>
<item><contentid>103</contentid><contenttypeid>39</contenttypeid><cat3>A05020900</cat3><dist>510</dist><title>온도</title><addr1>서울특별시 성동구 서울숲2길 00</addr1></item>
</items></body></response>''');

const placeDetail = {
  'id': '100',
  'type': 39,
  'title': '성수 작은식당',
  'address': '서울특별시 성동구 서울숲길 00',
  'latitude': 37.54,
  'longitude': 127.04,
  'overview': '제철 나물과 솥밥을 내는 작은 식당이에요.',
  'hours': '11:30~21:00',
  'closed': '월요일',
  'menu': '솥밥',
  'fee': '',
  'tel': '02-000-0000',
  'images': [
    'https://tong.visitkorea.or.kr/a.jpg',
    'https://tong.visitkorea.or.kr/b.jpg',
  ],
};

const sharedPlace = DateSpot(
  id: '100',
  title: '성수 작은식당',
  address: '서울특별시 성동구 서울숲길 00',
);

/// 화면에 필요한 서버 응답. [overrides]로 경로별 응답을 바꾼다.
DaonApi fakeApi({
  Map<String, http.Response Function(http.Request request)> overrides =
      const {},
  List<http.Request>? sent,
}) => DaonApi(
  client: MockClient((request) async {
    sent?.add(request);
    final path = request.url.path;
    for (final MapEntry(:key, :value) in overrides.entries) {
      if (path.startsWith(key)) return value(request);
    }
    if (path.startsWith('/call-history/')) {
      return json({
        'partners': [
          // MySQL의 SUM은 문자열로 온다
          {
            'partner_id': 2,
            'count': '2',
            'step': 1,
            'my_agree': 0,
            'partner_agree': 1,
          },
          {
            'partner_id': 3,
            'count': '1',
            'step': 2,
            'my_agree': 2,
            'partner_agree': 1,
          },
          {
            'partner_id': 4,
            'count': '4',
            'step': 3,
            'my_agree': 2,
            'partner_agree': 2,
          },
        ],
      });
    }
    if (path.startsWith('/date-partners/')) {
      return json({
        'partners': [
          {
            'partner_id': 4,
            'nickname': '노을',
            'latitude': 37.6,
            'longitude': 127.1,
          },
          {
            'partner_id': 5,
            'nickname': '바다결',
            'latitude': 37.4,
            'longitude': 126.9,
          },
        ],
      });
    }
    if (path == '/api/date-spots') {
      return http.Response.bytes(
        request.url.queryParameters['type'] == '39'
            ? spotsXml
            : utf8.encode(
              '<response><header><resultCode>0000</resultCode></header></response>',
            ),
        200,
      );
    }
    if (path.startsWith('/api/date-spots/')) return json(placeDetail);
    if (path.endsWith('/places')) return json({'success': true}, 201);
    if (path.startsWith('/chat-rooms/')) {
      return json({
        'rooms': [
          {
            'id': 9,
            'user1_id': 4,
            'user2_id': 1,
            'created_at': '2026-12-12T03:00:00.000Z',
            'last_message': '성수 쪽 어떠세요?',
            'last_message_at': '2026-12-20T03:00:00.000Z',
          },
          {
            'id': 8,
            'user1_id': 1,
            'user2_id': 3,
            'created_at': '2026-12-02T03:00:00.000Z',
            'last_message': null,
            'last_message_at': null,
          },
        ],
      });
    }
    if (path.startsWith('/chat-messages/')) return json({'messages': []});
    if (path.endsWith('/photos') && request.method == 'GET') {
      return json({
        'photos': [11, 12, 13],
        'max': 6,
      });
    }
    if (path.endsWith('/profile') && request.method == 'GET') {
      return json({
        'username': 'junseok',
        'nickname': '준석',
        'interests': '4,8',
      });
    }
    return json({'success': true, 'step': 1});
  }),
);

const conversation =
    'A: 저도 한강 런닝 좋아해요. 그럼 우린 한강 파트너네요.\n'
    'B: 진짜요? 저 파스타 완전 좋아하는데 다음엔 레시피 공유해 줘야겠어요.';

const summary = {
  '주제탐색': {
    'A': {'대표 발화': '저도 한강 런닝 좋아해요.', '잘 드러난 부분': '공통 관심사를 찾음', '아쉬운 부분': ''},
    'B': {'잘 드러난 부분': '질문을 이어 감', '아쉬운 부분': '주제 전환이 빠름'},
  },
  '자아노출': {
    'A': {'잘 드러난 부분': '취향을 편하게 이야기함', '아쉬운 부분': '감정 표현이 적음'},
  },
  '경청협력': {
    'A': {
      '대표 발화': '저도 한강 런닝 좋아해요. 그럼 우린 한강 파트너네요.',
      '잘 드러난 부분': 'B의 운동 취향을 받아 자신과의 공통점으로 연결함',
      '아쉬운 부분': '‘언제든지요’라고만 답해 구체적 일정 논의가 빠져 있음',
    },
    'B': {
      '대표 발화': '진짜요? 저 파스타 완전 좋아하는데 다음엔 레시피 공유해 줘야겠어요.',
      '잘 드러난 부분': 'A의 요리 관심을 듣고 적극적 호응과 제안을 함',
      '아쉬운 부분': '추가 질문을 하지 않아 대화 깊이가 조금 부족함',
    },
  },
};

class FakeAnalysisStorage extends AnalysisStorageService {
  FakeAnalysisStorage([List<Map<String, dynamic>>? records])
    : records =
          records ??
          [
            {'partner': '2', 'date': '2026-12-23T21:04:00', 'isProcessing': true},
            {
              'partner': '3',
              'date': '2026-12-20T21:04:00',
              'isProcessing': false,
              'conversation': conversation,
              'summary': summary,
            },
            {
              'partner': '4',
              'date': '2026-12-18T20:11:00',
              'isProcessing': false,
              'failed': true,
              'message': '대화를 글로 옮기지 못했어요.',
            },
          ];

  List<Map<String, dynamic>> records;
  String? mySpeaker;

  @override
  Future<List<Map<String, dynamic>>> loadAnalyses() async => records;

  @override
  Future<void> clear() async => records = [];

  @override
  Future<void> setMySpeaker(Map<String, dynamic> record, String speaker) async {
    mySpeaker = speaker;
  }
}

final predictions = [
  {'partner': '2', 'date': '2026-12-23T21:04:00', 'result': '62'},
  {'partner': '2', 'date': '2026-12-20T21:04:00', 'result': '61'},
  {'partner': '3', 'date': '2026-12-18T20:11:00', 'result': '38'},
].map((record) => jsonEncode({...record, 'isProcessing': false})).toList();

/// 앱과 같은 테마와 Provider로 감싼다.
///
/// 계속 움직이는 그림이 있어 [animate]가 아니면 애니메이션을 끈다.
Widget app(
  Widget home, {
  double textScale = 1,
  bool tab = false,
  bool animate = false,
}) =>
    ChangeNotifierProvider(
      create: (_) => AnalysisPredictionProvider(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: !animate,
              ),
              child: child!,
            ),
        home: tab ? Scaffold(body: home) : home,
      ),
    );
