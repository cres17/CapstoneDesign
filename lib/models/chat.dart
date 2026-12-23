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

class ChatMessage {
  const ChatMessage({
    required this.senderId,
    required this.text,
    this.createdAt,
  });

  /// 저장된 메시지(`sender_id`)와 실시간 메시지(`senderId`)를 함께 받는다.
  factory ChatMessage.fromJson(Map<dynamic, dynamic> json) => ChatMessage(
    senderId: num.parse('${json['sender_id'] ?? json['senderId']}').toInt(),
    text: '${json['message'] ?? ''}',
    createdAt: DateTime.tryParse('${json['created_at']}'),
  );

  final int senderId;
  final String text;
  final DateTime? createdAt;
}
