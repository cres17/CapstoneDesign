import 'dart:convert';
import 'dart:io';

import 'package:capstone_porj/config/app_config.dart';
import 'package:capstone_porj/models/chat.dart';
import 'package:capstone_porj/models/date_spot.dart';
import 'package:capstone_porj/models/relationship.dart';
import 'package:capstone_porj/services/api_auth.dart';
import 'package:capstone_porj/services/auth_service.dart';
import 'package:capstone_porj/models/my_profile.dart';
import 'package:http/http.dart' as http;

/// 화면에 그대로 보여 줄 수 있는 실패 이유.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  static const offline = ApiException('서버에 연결할 수 없어요. 인터넷 연결을 확인해주세요.');
  static const expired = ApiException('로그인이 만료되었어요. 다시 로그인해주세요.');
  static const failed = ApiException('요청을 처리하지 못했어요. 잠시 후 다시 시도해주세요.');

  @override
  String toString() => message;
}

/// 로그인한 사용자의 관계·채팅·장소 조회. 실패는 모두 [ApiException]으로 알린다.
class DaonApi {
  DaonApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<Relationship>> relationships() async {
    final data = await _get('/call-history/${await _userId()}');
    return _list(data, 'partners').map(Relationship.fromJson).toList();
  }

  /// 다음 단계에 동의하거나 거절한다. 거절하면 서버가 두 사람의 기록을 지운다.
  Future<void> answer(Relationship relationship, {required bool agree}) =>
      _send(
        () async => _client.post(
          _uri('/call-partner/step'),
          headers: await ApiAuth.headers(),
          body: jsonEncode({
            'partnerId': relationship.partnerId,
            'agree': agree,
            'nextStep': relationship.nextStep,
          }),
        ),
      );

  /// [userId]가 올린 사진의 번호. 첫 번호가 대표 사진이다.
  Future<List<int>> photos(int userId) async {
    final data = await _get('/users/$userId/photos');
    return data is Map && data['photos'] is List
        ? (data['photos'] as List).whereType<int>().toList()
        : throw ApiException.failed;
  }

  Future<List<int>> myPhotos() async => photos(await _userId());

  Future<void> addPhoto(File photo) async {
    final request = http.MultipartRequest(
      'POST',
      _uri('/users/${await _userId()}/photos'),
    );
    request.headers.addAll(await ApiAuth.headers(json: false));
    request.files.add(await AuthService.imagePart('photo', photo));
    await _send(
      () async => http.Response.fromStream(await _client.send(request)),
      // 사진은 일반 요청보다 오래 걸린다
      timeout: const Duration(seconds: 60),
    );
  }

  Future<void> deletePhoto(int photoId) async {
    final uri = _uri('/users/${await _userId()}/photos/$photoId');
    await _send(
      () async =>
          _client.delete(uri, headers: await ApiAuth.headers(json: false)),
    );
  }

  Future<void> setMainPhoto(int photoId) =>
      _putMine('photos/main', {'photoId': photoId});

  Future<MyProfile> myProfile() async =>
      MyProfile.fromJson(await _get('/users/${await _userId()}/profile'));

  Future<void> updateProfile({
    required String nickname,
    required String interests,
  }) => _putMine('profile', {'nickname': nickname, 'interests': interests});

  Future<void> changePassword({
    required String current,
    required String next,
  }) => _putMine('password', {'current': current, 'next': next});

  Future<void> _putMine(String path, Map<String, Object?> body) async {
    final uri = _uri('/users/${await _userId()}/$path');
    await _send(
      () async => _client.put(
        uri,
        headers: await ApiAuth.headers(),
        body: jsonEncode(body),
      ),
    );
  }

  Future<List<DatePartner>> datePartners() async {
    final data = await _get('/date-partners/${await _userId()}');
    return _list(data, 'partners').map(DatePartner.fromJson).toList();
  }

  Future<List<DateSpot>> dateSpots(
    double latitude,
    double longitude, {
    PlaceCategory category = PlaceCategory.food,
  }) async {
    final response = await _send(
      () async => _client.get(
        _uri('/api/date-spots', {
          'lat': '$latitude',
          'lng': '$longitude',
          'rows': '100',
          'type': '${category.type}',
        }),
        headers: await ApiAuth.headers(json: false),
      ),
    );
    try {
      return DateSpot.parse(utf8.decode(response.bodyBytes));
    } on Exception {
      throw const ApiException('장소 정보를 불러오지 못했어요. 잠시 후 다시 시도해주세요.');
    }
  }

  Future<PlaceDetail> placeDetail(DateSpot spot) async {
    try {
      return PlaceDetail.fromJson(
        await _get('/api/date-spots/${spot.id}?type=${spot.category.type}'),
      );
    } on FormatException {
      throw ApiException.failed;
    }
  }

  /// 채팅방에 장소를 공유한다. [message]가 있으면 이어서 보낸다.
  Future<void> sharePlace(
    DateSpot spot, {
    required int roomId,
    String message = '',
  }) => _send(
    () async => _client.post(
      _uri('/chat-rooms/$roomId/places'),
      headers: await ApiAuth.headers(),
      body: jsonEncode({
        'id': spot.id,
        'type': spot.category.type,
        'message': message,
      }),
    ),
  );

  Future<List<ChatRoom>> chatRooms() async {
    final userId = await _userId();
    final data = await _get('/chat-rooms/$userId');
    return [
      for (final room in _list(data, 'rooms')) ChatRoom.fromJson(room, userId),
    ];
  }

  /// 데이트에 서로 동의하면 서버가 채팅방을 하나 만든다.
  Future<ChatRoom> chatRoomWith(int partnerId) async {
    final rooms = await chatRooms();
    return rooms.where((room) => room.partnerId == partnerId).firstOrNull ??
        (throw const ApiException('채팅방을 찾지 못했어요. 잠시 후 다시 시도해주세요.'));
  }

  Future<List<ChatMessage>> messages(int roomId) async {
    final data = await _get('/chat-messages/$roomId');
    return _list(data, 'messages').map(ChatMessage.fromJson).toList();
  }

  Future<int> _userId() async {
    final id = int.tryParse(await AuthService.getUserId() ?? '');
    if (id == null) throw ApiException.expired;
    return id;
  }

  Uri _uri(String path, [Map<String, String>? query]) => Uri.parse(
    '${AppConfig.serverUrl}$path',
  ).replace(queryParameters: query);

  Future<dynamic> _get(String path) async {
    final response = await _send(
      () async => _client.get(
        _uri(path),
        headers: await ApiAuth.headers(json: false),
      ),
    );
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException.failed;
    }
  }

  Future<http.Response> _send(
    Future<http.Response> Function() request, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } catch (_) {
      throw ApiException.offline;
    }
    if (response.statusCode == 200 || response.statusCode == 201) {
      return response;
    }
    if (response.statusCode == 401) throw ApiException.expired;
    throw _serverMessage(response);
  }

  static ApiException _serverMessage(http.Response response) {
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final error = data is Map ? data['error'] : null;
      // 5xx의 '서버 오류' 같은 문구는 사용자가 할 수 있는 일을 알려 주지 않는다
      if (error is String && response.statusCode < 500) {
        return ApiException(error);
      }
    } on FormatException {
      // 본문이 JSON이 아니면 공통 안내를 쓴다
    }
    return ApiException.failed;
  }

  static List<Map<String, dynamic>> _list(dynamic data, String key) {
    final list = data is Map ? data[key] : null;
    if (list is! List) throw ApiException.failed;
    return list.cast<Map<String, dynamic>>();
  }
}
