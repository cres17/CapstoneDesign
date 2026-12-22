import 'dart:convert';

import 'package:capstone_porj/config/app_config.dart';
import 'package:capstone_porj/services/partner_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'jwtToken': 'token'}));

  PartnerFinder finder(MockClientHandler handler) =>
      PartnerFinder(client: MockClient(handler), retryDelay: Duration.zero);

  test('상대가 없으면 다시 요청하고 정해지면 id를 돌려준다', () async {
    var requests = 0;
    final result =
        await finder((request) async {
          expect(request.url.toString(), AppConfig.matchingUrl);
          requests++;
          // 404가 maxFailures보다 많아도 포기하지 않는다
          return requests <= 8
              ? http.Response('{}', 404)
              : http.Response(jsonEncode({'matchedUserId': 7}), 200);
        }).find();
    expect(result, 7);
    expect(requests, 9);
  });

  test('취소하면 기다리던 중이라도 멈추고 더 요청하지 않는다', () async {
    var requests = 0;
    final waiting = PartnerFinder(
      client: MockClient((_) async {
        requests++;
        return http.Response('{}', 404);
      }),
      retryDelay: const Duration(minutes: 1),
    );
    final result = waiting.find();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    waiting.cancel();
    expect(await result.timeout(const Duration(seconds: 1)), isNull);
    expect(requests, 1);
  });

  test('로그인이 만료되면 반복하지 않고 알린다', () async {
    var requests = 0;
    await expectLater(
      finder((_) async {
        requests++;
        return http.Response('{}', 401);
      }).find(),
      throwsA(isA<MatchException>()),
    );
    expect(requests, 1);
  });

  test('서버 오류나 연결 실패가 이어지면 멈춘다', () async {
    var requests = 0;
    await expectLater(
      finder((_) async {
        requests++;
        if (requests.isEven) throw http.ClientException('offline');
        return http.Response('error', 500);
      }).find(),
      throwsA(isA<MatchException>()),
    );
    expect(requests, 5);
  });
}
