import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 사진을 아직 받는 중인 것으로 둔다.
///
/// 테스트의 HttpClient는 모든 요청에 400을 돌려준다. 사진이 실패하면 그 사이 화면에서
/// 사라진 이미지의 오류를 받을 곳이 없어 화면과 상관없는 이유로 테스트가 실패한다.
void holdPhotos() => HttpOverrides.global = _PhotoOverrides();

class _PhotoOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _PhotoClient();
}

class _PhotoClient extends Fake implements HttpClient {
  @override
  set autoUncompress(bool value) {}

  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      Completer<HttpClientRequest>().future;
}
