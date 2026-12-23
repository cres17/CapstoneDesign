import 'dart:convert';

import 'package:capstone_porj/config/app_config.dart';
import 'package:capstone_porj/services/api_auth.dart';
import 'package:http/http.dart' as http;

typedef NicknameLoader =
    Future<Map<String, String>> Function(Iterable<String> userIds);

/// 사용자 id를 닉네임으로 바꾼다. 한 번 읽은 닉네임은 앱이 켜져 있는 동안 다시 요청하지 않는다.
class NicknameService {
  const NicknameService._();

  /// 닉네임을 읽지 못했을 때 id 대신 보여 줄 이름.
  static const unknown = '상대방';

  static final Map<String, String> _cache = {};

  static void clearCache() => _cache.clear();

  static Future<Map<String, String>> load(
    Iterable<String> userIds, {
    http.Client? client,
  }) async {
    final ids = userIds.toSet();
    final missing = ids.where((id) => !_cache.containsKey(id)).toList();
    if (missing.isNotEmpty) {
      final httpClient = client ?? http.Client();
      try {
        await Future.wait(missing.map((id) => _fetch(id, httpClient)));
      } finally {
        if (client == null) httpClient.close();
      }
    }
    return {for (final id in ids) id: _cache[id] ?? unknown};
  }

  static Future<void> _fetch(String id, http.Client client) async {
    try {
      final response = await client
          .get(
            Uri.parse('${AppConfig.serverUrl}/users/$id'),
            headers: await ApiAuth.headers(json: false),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final nickname = data is Map ? data['nickname'] : null;
      if (nickname is String && nickname.isNotEmpty) _cache[id] = nickname;
    } catch (_) {
      // 읽지 못한 닉네임은 저장하지 않아 다음에 다시 시도한다
    }
  }
}
