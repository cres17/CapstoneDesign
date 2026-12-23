import 'dart:convert';
import 'dart:io';

import 'package:capstone_porj/services/daon_api.dart';
import 'package:capstone_porj/widgets/interest_chips.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user_id': 1,
      'jwtToken': 'token',
    });
  });

  test('사진을 내 계정에 토큰과 함께 올리고, 여섯 장이 넘으면 이유를 알린다', () async {
    final directory = await Directory.systemTemp.createTemp('daon_photo');
    addTearDown(() => directory.delete(recursive: true));
    final photo = await File('${directory.path}/a.jpg').writeAsBytes([1, 2, 3]);
    final sent = <http.Request>[];
    var status = 201;
    final api = DaonApi(
      client: MockClient((request) async {
        sent.add(request);
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(
              status == 201 ? {'id': 7} : {'error': '사진은 6장까지 올릴 수 있어요.'},
            ),
          ),
          status,
        );
      }),
    );

    await api.addPhoto(photo);
    expect(sent.single.method, 'POST');
    expect(sent.single.url.path, '/users/1/photos');
    expect(sent.single.headers['Authorization'], 'Bearer token');
    final body = latin1.decode(sent.single.bodyBytes);
    expect(body, contains('name="photo"'));
    expect(body, contains('image/jpeg'));

    status = 409;
    await expectLater(
      api.addPhoto(photo),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          '사진은 6장까지 올릴 수 있어요.',
        ),
      ),
    );
  });

  test('관심사 번호를 그대로 읽고 쓰며, 알 수 없는 번호는 버린다', () {
    expect(decodeInterests('3,4,8'), {2, 3, 7});
    expect(encodeInterests({7, 2, 3}), '3,4,8');
    expect(decodeInterests(null), isEmpty);
    expect(decodeInterests('0, 99,여행,2'), {1});
  });
}
