import 'dart:convert';

import 'package:capstone_porj/models/analysis_summary.dart';
import 'package:capstone_porj/models/chat.dart';
import 'package:capstone_porj/models/date_spot.dart';
import 'package:capstone_porj/screens/analysis/analysis_detail_screen.dart';
import 'package:capstone_porj/screens/analysis/analysis_screen.dart';
import 'package:capstone_porj/screens/auth/login_screen.dart';
import 'package:capstone_porj/screens/auth/signup_screen.dart';
import 'package:capstone_porj/screens/call_history_screen.dart';
import 'package:capstone_porj/screens/chat/chat_screen.dart';
import 'package:capstone_porj/screens/date_recommendation/date_recommendation_screen.dart';
import 'package:capstone_porj/screens/date_recommendation/place_detail_screen.dart';
import 'package:capstone_porj/screens/main/main_screen.dart';
import 'package:capstone_porj/screens/milestone_screen.dart';
import 'package:capstone_porj/screens/prediction/prediction_screen.dart';
import 'package:capstone_porj/screens/settings/settings_screen.dart';
import 'package:capstone_porj/screens/splash/splash_screen.dart';
import 'package:capstone_porj/services/daon_api.dart';
import 'package:capstone_porj/widgets/hearts.dart';
import 'package:capstone_porj/widgets/photo_pager.dart';
import 'package:capstone_porj/widgets/place/place_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/photo_http.dart';
import 'support/screen_fixture.dart';

Future<Coordinates> _here() async => (latitude: 37.5, longitude: 127.0);

Widget _milestone({required int step}) => MilestoneScreen(
  me: (userId: 1, file: null),
  partnerId: 2,
  partnerName: '이름이아주아주긴상대방',
  step: step,
);

/// 스크롤하지 않고 화면 전체를 다룰 수 있는 크기
void _useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

ChatOpener _recordChat(List<(int, String)> opened) =>
    (_, {required api, required partnerId, required nickname}) async =>
        opened.add((partnerId, nickname));

void main() {
  setUpAll(holdPlacePhotos);
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user_id': 1,
      'nickname': '준석',
      'username': 'junseok',
      'jwtToken': 'token',
      'prediction_results': predictions,
    });
  });

  // 값의 두 번째는 메인 화면의 탭으로 들어가는지
  final screens = <String, (Widget Function(), bool)>{
    '시작': (() => const SplashScreen(), false),
    '로그인': (() => const LoginScreen(), false),
    '회원가입': (() => const SignupScreen(), false),
    '메인': (() => const MainScreen(), false),
    '통화내역': (
      () => CallHistoryScreen(api: fakeApi(), loadNicknames: loadNicknames),
      true,
    ),
    '대화 분석': (
      () => AnalysisScreen(
        storage: FakeAnalysisStorage(),
        loadNicknames: loadNicknames,
      ),
      false,
    ),
    '대화 분석 상세': (
      () => AnalysisDetailScreen(
        partner: '초여름',
        date: '2026-12-20 21:04',
        summary: AnalysisSummary.parse(summary, conversation: conversation),
        conversation: conversation,
      ),
      false,
    ),
    '호감도 예측': (
      () => const PredictionScreen(loadNicknames: loadNicknames),
      false,
    ),
    '데이트 장소': (
      () => DateRecommendationScreen(api: fakeApi(), locate: _here),
      true,
    ),
    '채팅': (
      () => ChatScreen(api: fakeApi(), loadNicknames: loadNicknames),
      true,
    ),
    '설정': (() => SettingsScreen(api: fakeApi()), true),
    '장소 상세': (
      () => PlaceDetailScreen(
        api: fakeApi(),
        spot: sharedPlace,
        partnerId: 4,
        partnerNickname: '노을',
        onShared: () {},
      ),
      false,
    ),
    '사진이 공개된 순간': (() => _milestone(step: 2), false),
    '데이트에 동의한 순간': (() => _milestone(step: 3), false),
  };
  for (final (size, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(360, 640), 1.6),
    (const Size(390, 844), 1.0),
  ]) {
    for (final MapEntry(key: name, value: (build, tab)) in screens.entries) {
      testWidgets('$name 화면은 $size, 글씨 $scale배에서 넘치지 않는다', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(app(build(), textScale: scale, tab: tab));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        if (name == '데이트 장소') {
          await tester.tap(find.text('노을님과 만날 곳 찾기'));
          await tester.pumpAndSettle();
          expect(find.byType(DatePlaceCard), findsWidgets);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  group('통화내역', () {
    testWidgets('답할 차례인 상대만 버튼을 보여 주고, 동의하면 다음 단계를 보낸다', (tester) async {
      final sent = <http.Request>[];
      await tester.pumpWidget(
        app(
          CallHistoryScreen(
            api: fakeApi(sent: sent),
            loadNicknames: loadNicknames,
          ),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('통화 2회'), findsOneWidget);
      expect(find.bySemanticsLabel('3단계 중 1단계, 통화'), findsOneWidget);
      expect(find.text('데이트에 답하기'), findsNothing);

      await tester.tap(find.text('사진 공개에 답하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '동의'));
      await tester.pumpAndSettle();

      final answer = sent.singleWhere(
        (request) => request.url.path == '/call-partner/step',
      );
      expect(jsonDecode(answer.body), {
        'partnerId': 2,
        'agree': true,
        'nextStep': 2,
      });
      expect(
        sent.where((request) => request.url.path.startsWith('/call-history/')),
        hasLength(2),
      );
    });

    testWidgets('애니메이션이 켜져 있어도 목록은 멈춰 있다', (tester) async {
      await tester.pumpWidget(
        app(
          CallHistoryScreen(api: fakeApi(), loadNicknames: loadNicknames),
          tab: true,
          animate: true,
        ),
      );
      // 계속 움직이는 그림이 있으면 여기서 끝나지 않는다
      await tester.pumpAndSettle();
      expect(find.text('통화 2회'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('서로 동의하면 사진이 공개되는 순간을 한 번만 보여 준다', (tester) async {
      var step = 1;
      Widget screen(Key key) => app(
        CallHistoryScreen(
          key: key,
          api: fakeApi(
            overrides: {
              '/call-history/':
                  (_) => json({
                    'partners': [
                      {
                        'partner_id': 2,
                        'count': '2',
                        'step': step,
                        'my_agree': step - 1,
                        'partner_agree': 1,
                      },
                    ],
                  }),
              '/call-partner/step': (_) {
                step = 2;
                return json({'success': true, 'step': step});
              },
            },
          ),
          loadNicknames: loadNicknames,
        ),
        tab: true,
        animate: true,
      );
      Future<void> settle() async {
        await tester.pumpAndSettle();
        await tester.pump(MilestoneScreen.photoWait);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(screen(const ValueKey('처음')));
      await settle();
      expect(find.byType(MilestoneScreen), findsNothing);

      await tester.tap(find.text('사진 공개에 답하기'));
      await settle();
      await tester.tap(find.widgetWithText(FilledButton, '동의'));
      await settle();
      expect(find.text('서로의 사진이\n공개됐어요'), findsOneWidget);
      expect(find.text('이제 민들레님의 얼굴을 볼 수 있어요'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('확인'));
      await settle();
      expect(find.byType(MilestoneScreen), findsNothing);
      expect(find.bySemanticsLabel('3단계 중 2단계, 사진 공개'), findsOneWidget);
      expect(find.text('데이트에 답하기'), findsOneWidget);

      await tester.pumpWidget(screen(const ValueKey('다시')));
      await settle();
      expect(find.byType(MilestoneScreen), findsNothing);
    });

    testWidgets('먼저 동의한 사람은 다음에 열 때 보고 채팅으로 이어 간다', (tester) async {
      SharedPreferences.setMockInitialValues({
        'user_id': 1,
        'jwtToken': 'token',
        'seen_relationship_steps': jsonEncode({'2': 1, '3': 2, '4': 2}),
      });
      final opened = <(int, String)>[];
      await tester.pumpWidget(
        app(
          CallHistoryScreen(
            api: fakeApi(),
            loadNicknames: loadNicknames,
            openChat: _recordChat(opened),
          ),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('서로 데이트에\n동의했어요'), findsOneWidget);
      expect(find.text('노을'), findsOneWidget);
      await tester.tap(find.text('채팅하기'));
      await tester.pumpAndSettle();
      expect(opened, [(4, '노을')]);
      expect(find.byType(MilestoneScreen), findsNothing);
    });

    testWidgets('데이트 단계인 상대는 채팅하기가 바로 보인다', (tester) async {
      _useTallScreen(tester);
      final opened = <(int, String)>[];
      await tester.pumpWidget(
        app(
          CallHistoryScreen(
            api: fakeApi(),
            loadNicknames: loadNicknames,
            openChat: _recordChat(opened),
          ),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('채팅하기'));
      await tester.pumpAndSettle();
      expect(opened, [(4, '노을')]);
    });

    testWidgets('공개된 사진이 여러 장이면 옆으로 넘겨 본다', (tester) async {
      _useTallScreen(tester);
      final sent = <http.Request>[];
      await tester.pumpWidget(
        app(
          CallHistoryScreen(
            api: fakeApi(sent: sent),
            loadNicknames: loadNicknames,
          ),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('초여름 사진 크게 보기'));
      await tester.pumpAndSettle();
      expect(sent.last.url.path, '/users/3/photos');
      PageDots dots() => tester.widget(find.byType(PageDots));
      expect((dots().count, dots().index), (3, 0));
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(dots().index, 1);
      await tester.tap(find.text('닫기'));
      await tester.pumpAndSettle();
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('불러오지 못하면 이유와 다시 시도를 보여 준다', (tester) async {
      var online = false;
      await tester.pumpWidget(
        app(
          CallHistoryScreen(
            api: fakeApi(
              overrides: {
                '/call-history/':
                    (_) =>
                        online
                            ? json({'partners': []})
                            : throw http.ClientException('offline'),
              },
            ),
            loadNicknames: loadNicknames,
          ),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(ApiException.offline.message), findsOneWidget);
      online = true;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(find.text('아직 통화내역이 없어요'), findsOneWidget);
    });
  });

  group('설정', () {
    Future<List<http.Request>> open(
      WidgetTester tester, {
      Map<String, http.Response Function(http.Request)> overrides = const {},
    }) async {
      _useTallScreen(tester);
      final sent = <http.Request>[];
      await tester.pumpWidget(
        app(
          SettingsScreen(api: fakeApi(sent: sent, overrides: overrides)),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      return sent;
    }

    testWidgets('다른 사진을 대표로 정하고, 대표 사진에는 그 버튼이 없다', (tester) async {
      final sent = await open(tester);
      expect(find.bySemanticsLabel('내 사진 1, 대표 사진'), findsOneWidget);
      expect(find.bySemanticsLabel('사진 추가'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('내 사진 1, 대표 사진'));
      await tester.pumpAndSettle();
      expect(find.text('대표 사진으로 하기'), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('내 사진 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('대표 사진으로 하기'));
      await tester.pumpAndSettle();
      final put = sent.singleWhere((request) => request.method == 'PUT');
      expect(put.url.path, '/users/1/photos/main');
      expect(jsonDecode(put.body), {'photoId': 12});
      expect(find.text('대표 사진을 바꿨어요.'), findsOneWidget);
    });

    testWidgets('여섯 장이면 더 올리지 못하고, 한 장이면 지우지 못한다', (tester) async {
      await open(
        tester,
        overrides: {
          '/users/1/photos': (_) => json({'photos': [1, 2, 3, 4, 5, 6]}),
        },
      );
      expect(find.bySemanticsLabel('내 사진 6'), findsOneWidget);
      expect(find.bySemanticsLabel('사진 추가'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await open(
        tester,
        overrides: {
          '/users/1/photos': (_) => json({'photos': [1]}),
        },
      );
      await tester.tap(find.bySemanticsLabel('내 사진 1, 대표 사진'));
      await tester.pumpAndSettle();
      expect(find.text('사진 지우기'), findsNothing);
    });

    testWidgets('저장된 관심사를 고쳐 닉네임과 함께 보낸다', (tester) async {
      final sent = await open(tester);
      await tester.tap(find.text('개인 정보'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), ' 새이름 ');
      await tester.tap(find.text('독서'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('저장하기'));
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();
      final put = sent.singleWhere((request) => request.method == 'PUT');
      expect(jsonDecode(put.body), {'nickname': '새이름', 'interests': '3,4,8'});
      expect(find.text('새이름'), findsOneWidget);
    });

    testWidgets('새 비밀번호가 서로 다르면 보내지 않고, 거절되면 이유를 보여 준다', (tester) async {
      final sent = await open(
        tester,
        overrides: {
          '/users/1/password':
              (_) => json({'error': '지금 비밀번호가 맞지 않아요.'}, 403),
        },
      );
      await tester.tap(find.text('비밀번호 바꾸기'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'old-password');
      await tester.enterText(fields.at(1), 'new-password');
      await tester.enterText(fields.at(2), 'other-password');
      await tester.tap(find.text('바꾸기'));
      await tester.pumpAndSettle();
      expect(find.text('새 비밀번호와 달라요'), findsOneWidget);
      expect(sent.where((request) => request.method == 'PUT'), isEmpty);

      await tester.enterText(fields.at(2), 'new-password');
      await tester.tap(find.text('바꾸기'));
      await tester.pumpAndSettle();
      expect(find.text('지금 비밀번호가 맞지 않아요.'), findsOneWidget);
      expect(jsonDecode(sent.last.body), {
        'current': 'old-password',
        'next': 'new-password',
      });
    });
  });

  group('데이트 장소', () {
    Future<void> open(
      WidgetTester tester,
      DaonApi api, {
      Future<bool> Function(Uri uri)? openMap,
      List<(int, String)>? opened,
      int? partnerId,
      bool fixedPartner = false,
      String partner = '노을',
    }) async {
      await tester.pumpWidget(
        app(
          DateRecommendationScreen(
            api: api,
            partnerId: partnerId,
            fixedPartner: fixedPartner,
            locate: _here,
            openMap: openMap ?? (_) async => true,
            openChat: _recordChat(opened ?? []),
          ),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('$partner님과 만날 곳 찾기'));
      await tester.pumpAndSettle();
    }

    testWidgets('두 사람의 중간 지점으로 찾고 지도를 연다', (tester) async {
      _useTallScreen(tester);
      final sent = <http.Request>[];
      Uri? opened;
      await open(
        tester,
        fakeApi(sent: sent),
        openMap: (uri) async {
          opened = uri;
          return true;
        },
      );
      final query = sent.last.url.queryParameters;
      expect(double.parse(query['lat']!), closeTo(37.55, 0.0001));
      expect(double.parse(query['lng']!), closeTo(127.05, 0.0001));
      expect(find.text('성수 작은식당'), findsOneWidget);
      expect(find.text('서울특별시 광진구 자양로 00 1층'), findsOneWidget);

      await tester.tap(find.text('성수 작은식당'));
      await tester.pumpAndSettle();
      expect(find.text('제철 나물과 솥밥을 내는 작은 식당이에요.'), findsOneWidget);
      expect(find.text('11:30~21:00'), findsOneWidget);
      // 알 수 없는 항목은 이름도 보이지 않는다
      expect(find.text('이용 요금'), findsNothing);
      await tester.tap(find.text('지도'));
      await tester.pump();
      expect(opened!.host, 'map.kakao.com');
      expect(opened!.pathSegments, ['link', 'map', '성수 작은식당,37.54,127.04']);
    });

    testWidgets('장소를 함께 보낼 말과 채팅에 공유하고 채팅방으로 간다', (tester) async {
      _useTallScreen(tester);
      final sent = <http.Request>[];
      final opened = <(int, String)>[];
      await open(tester, fakeApi(sent: sent), opened: opened);
      await tester.tap(find.text('한강 국수'));
      await tester.pumpAndSettle();
      expect(find.text('노을님과 갈 곳'), findsOneWidget);
      await tester.tap(find.text('노을님에게 공유하기'));
      await tester.pumpAndSettle();
      expect(find.text('둘만의 채팅방으로 보내요'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, ' 여기 어때요? ');
      await tester.tap(find.text('보내기'));
      await tester.pumpAndSettle();
      final share = sent.singleWhere((request) => request.method == 'POST');
      expect(share.url.path, '/chat-rooms/9/places');
      expect(jsonDecode(share.body), {
        'id': '101',
        'type': 39,
        'message': '여기 어때요?',
      });
      expect(opened, [(4, '노을')]);
    });

    testWidgets('상대가 여럿이면 누구와 갈지 고르고, 보다가 바꾼다', (tester) async {
      _useTallScreen(tester);
      final sent = <http.Request>[];
      await tester.pumpWidget(
        app(
          DateRecommendationScreen(api: fakeApi(sent: sent), locate: _here),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('누구와 만날까요?'), findsOneWidget);
      await tester.tap(find.text('바다결'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('바다결님과 만날 곳 찾기'));
      await tester.pumpAndSettle();
      expect(find.text('바다결님과 갈 곳'), findsOneWidget);
      double lat() => double.parse(sent.last.url.queryParameters['lat']!);
      expect(lat(), closeTo(37.45, 0.0001));

      await tester.enterText(find.byType(TextField), '한강');
      await tester.pumpAndSettle();
      expect(find.byType(DatePlaceCard), findsOneWidget);
      await tester.tap(find.text('바다결님과 갈 곳'));
      await tester.pumpAndSettle();
      expect(find.text('보는 중'), findsOneWidget);
      await tester.tap(find.text('노을'));
      await tester.pumpAndSettle();
      // 새 상대와의 가운데에서 다시 찾고, 앞 상대에게 쓰던 검색어는 지운다
      expect(find.text('노을님과 갈 곳'), findsOneWidget);
      expect(lat(), closeTo(37.55, 0.0001));
      expect(find.byType(DatePlaceCard), findsNWidgets(3));
    });

    testWidgets('채팅방에서 열면 그 상대로 정해져 있다', (tester) async {
      _useTallScreen(tester);
      await open(
        tester,
        fakeApi(),
        partnerId: 5,
        fixedPartner: true,
        partner: '바다결',
      );
      expect(find.text('바다결님과 갈 곳'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNothing);
    });

    testWidgets('함께 갈 상대가 없으면 어떻게 생기는지 알린다', (tester) async {
      await tester.pumpWidget(
        app(
          DateRecommendationScreen(
            api: fakeApi(
              overrides: {
                '/date-partners/': (_) => json({'partners': <Object>[]}),
              },
            ),
          ),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('함께 갈 상대가 아직 없어요'), findsOneWidget);
    });

    testWidgets('검색과 필터로 고르고, 없으면 조건을 지울 수 있다', (tester) async {
      _useTallScreen(tester);
      final sent = <http.Request>[];
      await open(tester, fakeApi(sent: sent));
      List<String> titles() =>
          tester
              .widgetList<DatePlaceCard>(find.byType(DatePlaceCard))
              .map((card) => card.spot.title)
              .toList();
      expect(titles(), ['성수 작은식당', '한강 국수', '가람 파스타']);

      await tester.tap(find.byTooltip('필터'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3km 안'));
      await tester.tap(find.widgetWithText(ChoiceChip, '한식'));
      await tester.tap(find.text('이름 순'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2곳 보기'));
      await tester.pumpAndSettle();
      expect(titles(), ['성수 작은식당', '한강 국수']);
      expect(find.byTooltip('필터, 3개 적용 중'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '없는 가게');
      await tester.pumpAndSettle();
      expect(find.text('조건에 맞는 곳이 없어요'), findsOneWidget);
      await tester.tap(find.text('조건 지우기'));
      await tester.pumpAndSettle();
      expect(titles(), hasLength(3));

      // 음식점과 카페는 한 번에 받고, 다른 종류는 고를 때 받는다
      int lists() => sent.where((r) => r.url.path == '/api/date-spots').length;
      await tester.tap(find.text('카페'));
      await tester.pumpAndSettle();
      expect(titles(), ['온도']);
      expect(lists(), 1);
      await tester.tap(find.text('볼거리'));
      await tester.pumpAndSettle();
      expect(find.text('가까운 곳이 없어요'), findsOneWidget);
      expect(sent.last.url.queryParameters['type'], '12');
      expect(lists(), 2);
    });

    testWidgets('상대의 위치가 없으면 엉뚱한 곳을 찾지 않고 알린다', (tester) async {
      final sent = <http.Request>[];
      await open(
        tester,
        fakeApi(
          sent: sent,
          overrides: {
            '/date-partners/':
                (_) => json({
                  'partners': [
                    {
                      'partner_id': 4,
                      'nickname': '노을',
                      'latitude': null,
                      'longitude': null,
                    },
                  ],
                }),
          },
        ),
      );
      expect(find.textContaining('노을님이 위치를 등록하지 않아'), findsOneWidget);
      expect(sent.where((r) => r.url.path == '/api/date-spots'), isEmpty);
    });
  });

  group('로그인과 회원가입', () {
    testWidgets('빈칸은 보내지 않고, 실패하면 이유를 보여 준다', (tester) async {
      var requests = 0;
      await tester.pumpWidget(
        app(
          LoginScreen(
            login: (id, password) async {
              requests++;
              return '아이디 또는 비밀번호가 올바르지 않습니다.';
            },
          ),
        ),
      );
      final submit = find.widgetWithText(FilledButton, '로그인');
      await tester.tap(submit);
      await tester.pump();
      expect(find.text('아이디를 입력해주세요'), findsOneWidget);
      expect(requests, 0);

      await tester.enterText(find.byType(TextFormField).first, 'junseok');
      await tester.enterText(find.byType(TextFormField).last, 'password');
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('아이디 또는 비밀번호가 올바르지 않습니다.'), findsOneWidget);
      expect(requests, 1);
    });

    testWidgets('가입 규칙을 서버에 보내기 전에 알려 준다', (tester) async {
      tester.view.physicalSize = const Size(390, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const SignupScreen()));
      await tester.enterText(find.byType(TextFormField).at(1), '1234567');
      await tester.tap(find.widgetWithText(FilledButton, '회원가입'));
      await tester.pump();
      expect(find.text('아이디를 입력해주세요'), findsOneWidget);
      expect(find.text('비밀번호는 8자 이상 입력해주세요'), findsOneWidget);
      expect(find.text('닉네임을 입력해주세요'), findsOneWidget);
    });
  });

  testWidgets('대화 분석은 나와 상대를 나눠 보여 주고 바꿀 수 있다', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = FakeAnalysisStorage();
    await tester.pumpWidget(
      app(AnalysisScreen(storage: storage, loadNicknames: loadNicknames)),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('대화를 글로 옮기지 못했어요.'), findsOneWidget);
    // 목록에서 어떤 대화였는지 실제 발화로 알아볼 수 있다
    expect(find.text('“저도 한강 런닝 좋아해요.”'), findsOneWidget);
    await tester.tap(find.text('자세히 보기'));
    await tester.pumpAndSettle();
    expect(find.text('나'), findsOneWidget);
    await tester.tap(find.text('경청협력'));
    await tester.pump();
    expect(find.textContaining('한강 파트너네요.”'), findsOneWidget);
    await tester.tap(find.text('나와 상대가 바뀌어 있어요'));
    await tester.pump();
    expect(storage.mySpeaker, 'B');
  });

  testWidgets('호감도는 최근 결과를 크게, 지난 결과를 누르면 바꿔 보여 준다', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(const PredictionScreen(loadNicknames: loadNicknames)),
    );
    await tester.pumpAndSettle();
    HeartGauge gauge() => tester.widget<HeartGauge>(find.byType(HeartGauge));
    expect(gauge().score, 62);
    expect(find.text('+12'), findsOneWidget);
    expect(find.text('상승'), findsOneWidget);

    await tester.tap(find.text('12 내렸어요'));
    await tester.pumpAndSettle();
    expect(gauge().score, 38);
    expect(find.text('초여름님과의 대화,\n호감이 내려갔어요'), findsOneWidget);
    expect(find.text('하락'), findsOneWidget);
  });

  testWidgets('채팅 목록은 마지막 메시지를 보여 준다', (tester) async {
    await tester.pumpWidget(
      app(ChatScreen(api: fakeApi(), loadNicknames: loadNicknames), tab: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('노을'), findsOneWidget);
    expect(find.text('성수 쪽 어떠세요?'), findsOneWidget);
    expect(find.text('대화를 시작해보세요'), findsOneWidget);
  });

  testWidgets('공유한 장소는 카드로 보이고 누르면 그 장소를 연다', (tester) async {
    DateSpot? opened;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: ChatMessageList(
            myUserId: 1,
            partnerId: 4,
            onOpenPlace: (spot) => opened = spot,
            messages: [
              ChatMessage.fromJson({
                'id': 5,
                'sender_id': 4,
                'message': '장소를 공유했어요: 온도 커피',
                'place': {
                  'id': '103',
                  'type': 39,
                  'title': '온도 커피',
                  'address': '서울 성동구',
                  'latitude': 37.5,
                  'longitude': 127,
                  'image': null,
                },
                'created_at': '2026-12-23T12:00:00.000Z',
              }),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('장소를 공유했어요: 온도 커피'), findsNothing);
    await tester.tap(find.text('온도 커피'));
    expect(opened!.id, '103');
    expect(opened!.category, PlaceCategory.cafe);
  });

  testWidgets('이어 보낸 메시지는 묶고 날짜가 바뀌면 나눈다', (tester) async {
    await tester.pumpWidget(
      app(
        Scaffold(
          body: ChatMessageList(
            myUserId: 1,
            partnerId: 4,
            messages: [
              for (final (sender, text, time) in [
                (4, '안녕하세요', '2026-12-22T21:02:00'),
                (4, '반가워요', '2026-12-22T21:02:30'),
                (1, '저도요', '2026-12-23T09:00:00'),
              ])
                ChatMessage.fromJson({
                  'sender_id': sender,
                  'message': text,
                  'created_at': time,
                }),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('12월 22일'), findsOneWidget);
    expect(find.textContaining('12월 23일'), findsOneWidget);
    expect(find.text('오후 9:02'), findsOneWidget);
    expect(find.text('오전 9:00'), findsOneWidget);
  });
}
