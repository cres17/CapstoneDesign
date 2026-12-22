import 'package:flutter/foundation.dart';

/// 개발 빌드에서만 남기는 로그. 대화문·상대 정보·위치·통화 연결 정보(SDP, ICE)는 넣지 않는다.
void appLog(String message) {
  if (kDebugMode) debugPrint(message);
}
