import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 장소 사진을 아직 받는 중인 것으로 둔다.
///
/// 테스트의 HttpClient는 모든 요청에 400을 돌려준다. 사진이 실패하면 그 사이 화면에서
/// 사라진 이미지의 오류를 받을 곳이 없어 화면과 상관없는 이유로 테스트가 실패한다.
void holdPlacePhotos() =>
    HttpOverrides.global = _PhotoOverrides(HttpOverrides.current!);

class _PhotoOverrides extends HttpOverrides {
  _PhotoOverrides(this._previous);

  final HttpOverrides _previous;

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _PhotoClient(_previous.createHttpClient(context));
}

class _PhotoClient extends Fake implements HttpClient {
  _PhotoClient(this._client);

  final HttpClient _client;

  @override
  set autoUncompress(bool value) => _client.autoUncompress = value;

  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      url.host == 'tong.visitkorea.or.kr'
          ? Completer<HttpClientRequest>().future
          : _client.getUrl(url);
}
