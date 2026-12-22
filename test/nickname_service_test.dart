import 'dart:convert';

import 'package:capstone_porj/services/nickname_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'jwtToken': 'token'});
    NicknameService.clearCache();
  });

  test('한 번 읽은 닉네임은 다시 요청하지 않고, 실패한 것만 다시 읽는다', () async {
    final requested = <String>[];
    var offline = true;
    final client = MockClient((request) async {
      final id = request.url.pathSegments.last;
      requested.add(id);
      if (id == '2' && offline) throw http.ClientException('offline');
      return http.Response.bytes(
        utf8.encode(jsonEncode({'id': 1, 'nickname': '하늘$id'})),
        200,
      );
    });

    expect(await NicknameService.load(['1', '2', '1'], client: client), {
      '1': '하늘1',
      '2': NicknameService.unknown,
    });
    offline = false;
    expect(await NicknameService.load(['1', '2'], client: client), {
      '1': '하늘1',
      '2': '하늘2',
    });
    // 처음 두 요청은 동시에 보내므로 순서는 정해져 있지 않다
    expect(requested, unorderedEquals(['1', '2', '2']));
  });
}
