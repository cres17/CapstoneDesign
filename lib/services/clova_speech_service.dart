import 'dart:convert';
import 'dart:io';

import 'package:capstone_porj/config/app_config.dart';
import 'package:capstone_porj/services/api_auth.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../utils/app_log.dart';

class ClovaSpeechService {
  /// 녹음 파일을 글로 바꾼다. 실패하면 null.
  ///
  /// CLOVA Speech 키는 서버에만 있고, 앱은 녹음 파일을 서버의 /api/stt로 보낸다.
  Future<String?> requestSpeechToText(String filePath) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${AppConfig.serverUrl}/api/stt'),
    );
    request.headers.addAll(await ApiAuth.headers(json: false));
    request.headers['Accept'] = 'application/json';
    request.files.add(
      http.MultipartFile.fromBytes(
        'media',
        await File(filePath).readAsBytes(),
        filename: 'call_record.aac',
        contentType: MediaType('audio', 'aac'),
      ),
    );

    final response = await http.Response.fromStream(
      await request.send().timeout(const Duration(minutes: 3)),
    );
    if (response.statusCode != 200) {
      appLog('STT 요청 실패: ${response.statusCode}');
      return null;
    }
    return parseTranscript(jsonDecode(utf8.decode(response.bodyBytes)));
  }

  /// CLOVA 응답에서 대화문을 꺼낸다. 화자 구분이 있으면 한 줄에 한 발화씩 적는다.
  static String? parseTranscript(dynamic data) {
    if (data is! Map) return null;
    final segments = data['segments'];
    if (segments is List && segments.isNotEmpty) {
      return segments
          .whereType<Map>()
          .map((segment) {
            final speaker =
                segment['speaker']?['name'] ??
                segment['diarization']?['label'] ??
                '';
            return '${'$speaker'.isEmpty ? '화자' : speaker}: '
                '${segment['text'] ?? ''}';
          })
          .join('\n');
    }
    final text = data['text'];
    return text is String ? text : null;
  }
}
