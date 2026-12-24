import 'package:shared_preferences/shared_preferences.dart';

/// 분석·예측 기록 목록을 다루는 규칙. 두 저장소가 같은 규칙을 쓴다.
///
/// 항목은 통화 하나의 결과이며 `isProcessing`이면 아직 결과를 기다리는 중,
/// `failed`이면 결과를 만들지 못한 통화다.
class CallRecords {
  const CallRecords._();

  /// 이보다 오래 기다린 항목은 앱이 종료되어 끝내지 못한 것으로 본다.
  static const staleAfter = Duration(minutes: 10);

  static const interruptedMessage = '앱이 종료되어 결과를 만들지 못했어요.';

  /// 지금 로그인한 계정. 로그인하지 않았으면 null
  static Future<int?> currentUser() async =>
      (await SharedPreferences.getInstance()).getInt('user_id');

  static Map<String, dynamic> processing({
    required String callId,
    required String partner,
    required DateTime now,
  }) => {
    'callId': callId,
    'partner': partner,
    'date': now.toIso8601String(),
    'isProcessing': true,
  };

  static Map<String, dynamic> failed({
    required String callId,
    required String partner,
    required DateTime now,
    required String message,
  }) => {
    'callId': callId,
    'partner': partner,
    'date': now.toIso8601String(),
    'isProcessing': false,
    'failed': true,
    'message': message,
  };

  /// 같은 통화의 '처리 중' 항목을 결과로 바꾸고 맨 앞에 넣는다.
  static List<Map<String, dynamic>> put(
    List<Map<String, dynamic>> records,
    Map<String, dynamic> record,
  ) => [
    record,
    ...records.where(
      (old) =>
          old['isProcessing'] != true ||
          old['partner'] != record['partner'] ||
          old['callId'] != record['callId'],
    ),
  ];

  /// 끝나지 않은 채 오래 남은 항목을 실패로 바꿔 보여 준다.
  static List<Map<String, dynamic>> settle(
    List<Map<String, dynamic>> records,
    DateTime now,
  ) => [
    for (final record in records)
      if (record['isProcessing'] == true && _isStale(record, now))
        {
          ...record,
          'isProcessing': false,
          'failed': true,
          'message': interruptedMessage,
        }
      else
        record,
  ];

  static bool _isStale(Map<String, dynamic> record, DateTime now) {
    final started = DateTime.tryParse('${record['date']}');
    return started == null || now.difference(started) > staleAfter;
  }
}
