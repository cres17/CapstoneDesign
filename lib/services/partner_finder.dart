import 'dart:async';
import 'dart:convert';

import 'package:capstone_porj/config/app_config.dart';
import 'package:capstone_porj/services/api_auth.dart';
import 'package:http/http.dart' as http;

class MatchException implements Exception {
  const MatchException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 상대가 정해질 때까지 `/match`를 다시 요청한다.
///
/// 화면을 닫거나 전화가 먼저 걸려 오면 [cancel]로 멈춘다. 상대가 없는 것(404)은 계속 기다리지만,
/// 로그인이 풀렸거나 서버에 계속 연결되지 않으면 [MatchException]으로 알린다.
class PartnerFinder {
  PartnerFinder({
    http.Client? client,
    this.retryDelay = const Duration(seconds: 3),
    this.maxFailures = 5,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration retryDelay;

  /// 연속으로 이만큼 실패하면 멈춘다. 404는 실패로 세지 않는다.
  final int maxFailures;

  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;

  void cancel() {
    if (isCancelled) return;
    _cancelled.complete();
    _client.close();
  }

  /// 매칭된 상대의 id. 취소했으면 null.
  Future<int?> find() async {
    var failures = 0;
    while (!isCancelled) {
      try {
        final response = await _client
            .get(
              Uri.parse(AppConfig.matchingUrl),
              headers: await ApiAuth.headers(json: false),
            )
            .timeout(const Duration(seconds: 10));
        if (isCancelled) return null;
        if (response.statusCode == 200) {
          final id = _partnerId(response.body);
          if (id != null) return id;
          failures++;
        } else if (response.statusCode == 401) {
          throw const MatchException('로그인이 만료되었습니다. 다시 로그인해주세요.');
        } else {
          failures = response.statusCode == 404 ? 0 : failures + 1;
        }
      } on MatchException {
        rethrow;
      } catch (_) {
        if (isCancelled) return null;
        failures++;
      }
      if (failures >= maxFailures) {
        throw const MatchException('서버에 연결할 수 없습니다. 잠시 후 다시 시도해주세요.');
      }
      await Future.any([
        Future<void>.delayed(retryDelay),
        _cancelled.future,
      ]);
    }
    return null;
  }

  static int? _partnerId(String body) {
    final decoded = jsonDecode(body);
    final id = decoded is Map ? decoded['matchedUserId'] : null;
    return id is num ? id.toInt() : int.tryParse('$id');
  }
}
