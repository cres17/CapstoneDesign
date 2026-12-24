import 'date_spot.dart';

class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.partnerId,
    this.createdAt,
    this.lastMessage,
    this.lastMessageAt,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json, int myUserId) =>
      ChatRoom(
        id: json['id'] as int,
        partnerId:
            (json['user1_id'] == myUserId ? json['user2_id'] : json['user1_id'])
                as int,
        createdAt: DateTime.tryParse('${json['created_at']}'),
        lastMessage: json['last_message'] as String?,
        lastMessageAt: DateTime.tryParse('${json['last_message_at']}'),
      );

  final int id;
  final int partnerId;
  final DateTime? createdAt;

  /// 가장 최근 메시지. 아직 주고받은 메시지가 없으면 null
  final String? lastMessage;
  final DateTime? lastMessageAt;
}

/// 목록을 읽는 사이에 실시간으로 받은 메시지를 [loaded] 뒤에 잇는다.
List<ChatMessage> withArrived(
  List<ChatMessage> loaded,
  List<ChatMessage> shown,
) {
  final last = loaded.lastOrNull?.id ?? 0;
  return [
    ...loaded,
    for (final message in shown)
      if ((message.id ?? 0) > last) message,
  ];
}

class ChatMessage {
  const ChatMessage({
    required this.senderId,
    required this.text,
    this.id,
    this.place,
    this.createdAt,
  });

  /// 저장된 메시지(`sender_id`)와 실시간 메시지(`senderId`)를 함께 받는다.
  factory ChatMessage.fromJson(Map<dynamic, dynamic> json) => ChatMessage(
    senderId: num.parse('${json['sender_id'] ?? json['senderId']}').toInt(),
    text: '${json['message'] ?? ''}',
    id: json['id'] as int?,
    place: DateSpot.fromShared(json['place']),
    createdAt: DateTime.tryParse('${json['created_at']}'),
  );

  /// 저장된 번호. 같은 메시지를 목록과 실시간으로 두 번 받았는지 가린다.
  final int? id;
  final int senderId;
  final String text;

  /// 공유한 장소. 있으면 글 대신 장소 카드로 보여 준다.
  final DateSpot? place;
  final DateTime? createdAt;
}
