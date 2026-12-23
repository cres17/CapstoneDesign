import 'dart:convert';

import 'package:capstone_porj/models/analysis_summary.dart';
import 'package:capstone_porj/models/chat.dart';
import 'package:capstone_porj/screens/analysis/analysis_detail_screen.dart';
import 'package:capstone_porj/screens/analysis/analysis_screen.dart';
import 'package:capstone_porj/screens/auth/login_screen.dart';
import 'package:capstone_porj/screens/auth/signup_screen.dart';
import 'package:capstone_porj/screens/call_history_screen.dart';
import 'package:capstone_porj/screens/chat/chat_screen.dart';
import 'package:capstone_porj/screens/date_recommendation/date_recommendation_screen.dart';
import 'package:capstone_porj/screens/main/main_screen.dart';
import 'package:capstone_porj/screens/milestone_screen.dart';
import 'package:capstone_porj/screens/prediction/prediction_screen.dart';
import 'package:capstone_porj/screens/settings/settings_screen.dart';
import 'package:capstone_porj/screens/splash/splash_screen.dart';
import 'package:capstone_porj/services/daon_api.dart';
import 'package:capstone_porj/widgets/hearts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/screen_fixture.dart';

Future<Coordinates> _here() async => (latitude: 37.5, longitude: 127.0);

Widget _milestone({required int step}) => MilestoneScreen(
  me: (userId: 1, file: null),
  partnerId: 2,
  partnerName: '이름이아주아주긴상대방',
  step: step,
);

void main() {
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
    '설정': (() => const SettingsScreen(), true),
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
          await tester.tap(find.text('데이트장소 추천'));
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
      expect(find.byType(FilledButton), findsOneWidget);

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
      var opened = 0;
      await tester.pumpWidget(
        app(
          CallHistoryScreen(
            api: fakeApi(),
            loadNicknames: loadNicknames,
            onOpenChat: () => opened++,
          ),
          tab: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('서로 데이트에\n동의했어요'), findsOneWidget);
      expect(find.text('노을'), findsOneWidget);
      await tester.tap(find.text('채팅하기'));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(find.byType(MilestoneScreen), findsNothing);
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

  group('데이트 장소', () {
    Future<void> open(
      WidgetTester tester,
      DaonApi api, {
      Future<bool> Function(Uri uri)? openMap,
    }) async {
      await tester.pumpWidget(
        app(
          DateRecommendationScreen(
            api: api,
            locate: _here,
            openMap: openMap ?? (_) async => true,
          ),
          tab: true,
        ),
      );
      await tester.tap(find.text('데이트장소 추천'));
      await tester.pumpAndSettle();
    }

    testWidgets('두 사람의 중간 지점으로 찾고 지도를 연다', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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

      await tester.tap(find.text('위치 보기').first);
      await tester.pump();
      expect(opened!.host, 'map.kakao.com');
      expect(opened!.pathSegments, ['link', 'map', '성수 작은식당,37.54,127.04']);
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
      expect(find.textContaining('노을님의 위치가 없어'), findsOneWidget);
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
