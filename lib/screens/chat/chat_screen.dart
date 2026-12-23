import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../config/app_config.dart';
import '../../constants/app_colors.dart';
import '../../models/chat.dart';
import '../../models/date_spot.dart';
import '../../services/api_auth.dart';
import '../../services/auth_service.dart';
import '../../services/daon_api.dart';
import '../../services/nickname_service.dart';
import '../../utils/date_label.dart';
import '../../widgets/partner_avatar.dart';
import '../../widgets/place/place_cards.dart';
import '../../widgets/soft/soft_motion.dart';
import '../../widgets/soft_card.dart';
import '../../widgets/speech_bubble.dart';
import '../../widgets/state_message.dart';
import '../../widgets/tag.dart';
import '../date_recommendation/date_recommendation_screen.dart';
import '../date_recommendation/place_detail_screen.dart';

typedef ChatOpener =
    Future<void> Function(
      BuildContext context, {
      required DaonApi api,
      required int partnerId,
      required String nickname,
    });

/// [partnerId]와의 채팅방을 찾아 연다. 돌아오면 끝난다.
Future<void> openChatRoom(
  BuildContext context, {
  required DaonApi api,
  required int partnerId,
  required String nickname,
}) async {
  final myUserId = int.tryParse(await AuthService.getUserId() ?? '');
  if (myUserId == null) throw ApiException.expired;
  final room = await api.chatRoomWith(partnerId);
  if (!context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder:
          (_) => ChatRoomPage(
            roomId: room.id,
            myUserId: myUserId,
            partnerId: partnerId,
            partnerNickname: nickname,
            api: api,
          ),
    ),
  );
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.api,
    this.loadNicknames = NicknameService.load,
  });

  final DaonApi? api;
  final NicknameLoader loadNicknames;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final DaonApi _api = widget.api ?? DaonApi();
  List<ChatRoom>? _rooms;
  Map<String, String> _nicknames = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final rooms = await _api.chatRooms();
      final nicknames = await widget.loadNicknames(
        rooms.map((room) => '${room.partnerId}'),
      );
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
        _nicknames = nicknames;
      });
    } on ApiException catch (error) {
      // 이미 보이는 목록은 지우지 않는다
      if (mounted && _rooms == null) setState(() => _error = error.message);
    }
  }

  Future<void> _open(ChatRoom room, String nickname) async {
    final prefs = await SharedPreferences.getInstance();
    final myUserId = prefs.getInt('user_id');
    if (!mounted || myUserId == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder:
            (_) => ChatRoomPage(
              roomId: room.id,
              myUserId: myUserId,
              partnerId: room.partnerId,
              partnerNickname: nickname,
              api: _api,
            ),
      ),
    );
    // 방에서 주고받은 메시지를 목록에 반영한다
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final rooms = _rooms;
    return TabPage(
      title: '채팅',
      child:
          _error != null
              ? StateMessage.error(message: _error!, onRetry: _load)
              : rooms == null
              ? const Center(child: CircularProgressIndicator())
              : rooms.isEmpty
              ? const StateMessage(
                icon: Icons.chat_bubble_outline_rounded,
                title: '아직 채팅할 수 있는 상대가 없어요',
                description: '통화내역에서 두 사람이 모두 데이트에 동의하면 채팅방이 열려요.',
              )
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    SoftCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          for (final (index, room) in rooms.indexed) ...[
                            if (index > 0)
                              const Divider(indent: 18, endIndent: 18),
                            _buildRoom(room),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
    );
  }

  Widget _buildRoom(ChatRoom room) {
    final text = Theme.of(context).textTheme;
    final nickname = _nicknames['${room.partnerId}'] ?? NicknameService.unknown;
    return InkWell(
      onTap: () => _open(room, nickname),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            ProfileAvatar(userId: room.partnerId, size: 54),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          nickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        recentLabel(room.lastMessageAt ?? room.createdAt),
                        style: text.bodySmall?.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                  Text(
                    room.lastMessage ?? '대화를 시작해보세요',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(fontSize: 15),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChatRoomPage extends StatefulWidget {
  const ChatRoomPage({
    super.key,
    required this.roomId,
    required this.myUserId,
    required this.partnerId,
    required this.partnerNickname,
    this.api,
  });

  final int roomId;
  final int myUserId;
  final int partnerId;
  final String partnerNickname;
  final DaonApi? api;

  @override
  State<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends State<ChatRoomPage> {
  late final DaonApi _api = widget.api ?? DaonApi();
  final _controller = TextEditingController();
  io.Socket? _socket;
  List<ChatMessage>? _messages;
  int _settled = 0;
  String? _error;
  bool _connected = false;

  @override
  void initState() {
    super.initState();
    _load();
    _connect();
  }

  @override
  void dispose() {
    _socket?.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    // 서버는 연결 시 보낸 토큰으로 사용자를 확인하고, 참여한 방에만 입장시킨다
    final token = await ApiAuth.token();
    if (!mounted) return;
    var connectedBefore = false;
    final socket = io.io(
      AppConfig.serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token ?? ''})
          .disableAutoConnect()
          .enableForceNew()
          .build(),
    );
    _socket = socket;
    socket
      ..onConnect((_) {
        socket.emit('joinRoom', widget.roomId);
        if (!mounted) return;
        setState(() => _connected = true);
        // 끊긴 동안 온 메시지를 다시 읽는다
        if (connectedBefore) _load();
        connectedBefore = true;
      })
      ..onDisconnect((_) {
        if (mounted) setState(() => _connected = false);
      })
      ..on('receiveMessage', (data) {
        if (!mounted || data is! Map || data['roomId'] != widget.roomId) return;
        final message = ChatMessage.fromJson(data);
        // 목록을 다시 읽는 사이에 온 메시지는 이미 들어 있을 수 있다
        final known =
            message.id != null &&
            (_messages ?? const []).any((other) => other.id == message.id);
        if (!known) setState(() => _messages = [...?_messages, message]);
      })
      ..on('messageError', (data) {
        if (!mounted || data is! Map) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${data['error']}')));
      })
      ..connect();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final messages = await _api.messages(widget.roomId);
      if (mounted) {
        setState(() {
          _messages = messages;
          _settled = messages.length;
        });
      }
    } on ApiException catch (error) {
      if (mounted && _messages == null) setState(() => _error = error.message);
    }
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty || !_connected) return;
    _socket?.emit('sendMessage', {'roomId': widget.roomId, 'message': text});
    _controller.clear();
  }

  /// 장소를 공유하고 나면 이 채팅방으로 돌아온다.
  void _returnHere(ModalRoute<Object?>? room) {
    if (!mounted) return;
    Navigator.popUntil(context, (route) => route == room || route.isFirst);
    _load();
  }

  void _findPlace() {
    final room = ModalRoute.of(context);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder:
            (_) => Scaffold(
              body: DateRecommendationScreen(
                api: _api,
                partnerId: widget.partnerId,
                fixedPartner: true,
                openChat:
                    (
                      _, {
                      required api,
                      required partnerId,
                      required nickname,
                    }) async => _returnHere(room),
              ),
            ),
      ),
    );
  }

  void _openPlace(DateSpot spot) {
    final room = ModalRoute.of(context);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder:
            (_) => PlaceDetailScreen(
              api: _api,
              spot: spot,
              partnerId: widget.partnerId,
              partnerNickname: widget.partnerNickname,
              onShared: () => _returnHere(room),
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = _messages;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: ChatAppBar(
        nickname: widget.partnerNickname,
        partnerId: widget.partnerId,
      ),
      body: Column(
        children: [
          if (!_connected && messages != null)
            Container(
              width: double.infinity,
              color: AppColors.lilac,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 20),
              child: const Text(
                '채팅 서버에 연결하고 있어요',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: AppColors.deepPurple),
              ),
            ),
          Expanded(
            child:
                _error != null
                    ? StateMessage.error(message: _error!, onRetry: _load)
                    : messages == null
                    ? const Center(child: CircularProgressIndicator())
                    : messages.isEmpty
                    ? StateMessage(
                      icon: Icons.waving_hand_rounded,
                      title: '첫 메시지를 보내보세요',
                      description: '${widget.partnerNickname}님과 서로 데이트에 동의했어요.',
                      actionLabel: '함께 갈 곳 찾기',
                      onAction: _findPlace,
                    )
                    : ChatMessageList(
                      messages: messages,
                      myUserId: widget.myUserId,
                      partnerId: widget.partnerId,
                      settled: _settled,
                      onOpenPlace: _openPlace,
                    ),
          ),
          _Composer(
            controller: _controller,
            enabled: _connected,
            onSend: _send,
            onFindPlace: _findPlace,
          ),
        ],
      ),
    );
  }
}

/// 상대의 사진과 이름이 있는 채팅방 윗부분.
class ChatAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatAppBar({
    super.key,
    required this.nickname,
    required this.partnerId,
  });

  final String nickname;
  final int partnerId;

  @override
  Size get preferredSize => const Size.fromHeight(66);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 66,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
    ),
    title: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProfileAvatar(userId: partnerId, size: 36),
        const SizedBox(width: 10),
        Flexible(child: Text(nickname, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );
}

/// 최근 메시지가 아래에 보이는 대화 목록.
class ChatMessageList extends StatelessWidget {
  const ChatMessageList({
    super.key,
    required this.messages,
    required this.myUserId,
    required this.partnerId,
    this.onOpenPlace,
    int? settled,
  }) : settled = settled ?? messages.length;

  final List<ChatMessage> messages;

  /// 이 순서부터는 화면이 열린 뒤에 온 메시지라 튀어나오며 나타난다
  final int settled;
  final int myUserId;
  final int partnerId;

  /// 공유한 장소를 눌렀을 때
  final ValueChanged<DateSpot>? onOpenPlace;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      itemCount: messages.length,
      itemBuilder: (context, reversed) {
        final index = messages.length - 1 - reversed;
        final message = messages[index];
        final previous = index > 0 ? messages[index - 1] : null;
        final next = index < messages.length - 1 ? messages[index + 1] : null;
        final newDay =
            previous == null ||
            !isSameDay(previous.createdAt, message.createdAt);
        // 같은 사람이 1분 안에 이어 보낸 메시지는 한 묶음으로 보인다
        final first = newDay || !_isGrouped(previous, message);
        final last = next == null || !_isGrouped(message, next);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (newDay)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(child: Tag(dayLabel(message.createdAt))),
              ),
            _Bubble(
              message: message,
              isMine: message.senderId == myUserId,
              partnerId: partnerId,
              first: first,
              last: last,
              animated: index >= settled,
              onOpenPlace: onOpenPlace,
            ),
          ],
        );
      },
    );
  }

  static bool _isGrouped(ChatMessage a, ChatMessage b) =>
      a.senderId == b.senderId &&
      isSameDay(a.createdAt, b.createdAt) &&
      clockLabel(a.createdAt) == clockLabel(b.createdAt);
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.isMine,
    required this.partnerId,
    required this.first,
    required this.last,
    required this.animated,
    required this.onOpenPlace,
  });

  final ChatMessage message;
  final bool isMine;
  final int partnerId;
  final bool first;
  final bool last;
  final bool animated;
  final ValueChanged<DateSpot>? onOpenPlace;

  @override
  Widget build(BuildContext context) {
    final place = message.place;
    final open = onOpenPlace;
    final bubble =
        place == null
            ? SpeechBubble(message.text, isMine: isMine, first: first)
            : PlaceMessage(
              spot: place,
              isMine: isMine,
              first: first,
              onTap: open == null ? null : () => open(place),
            );
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 14 : 6),
      child: Row(
        mainAxisAlignment:
            isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMine) ...[
            SizedBox(
              width: 38,
              child: first ? ProfileAvatar(userId: partnerId, size: 38) : null,
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (animated)
                  Appear.pop(
                    origin: isMine ? Alignment.topRight : Alignment.topLeft,
                    child: bubble,
                  )
                else
                  bubble,
                if (last)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 5, 4, 0),
                    child: Text(
                      clockLabel(message.createdAt),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.sub,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.onSend,
    required this.onFindPlace,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;
  final VoidCallback onFindPlace;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                tooltip: '함께 갈 곳 찾기',
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(50),
                  backgroundColor: AppColors.bubble,
                  foregroundColor: AppColors.rose,
                ),
                onPressed: onFindPlace,
                icon: const Icon(Icons.location_on_outlined, size: 25),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  decoration: InputDecoration(
                    hintText: '메시지를 입력하세요',
                    counterText: '',
                    fillColor: AppColors.lavender,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(25),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(25),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                tooltip: '보내기',
                style: IconButton.styleFrom(fixedSize: const Size.square(50)),
                onPressed: enabled ? onSend : null,
                icon: const Icon(Icons.arrow_upward_rounded, size: 26),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
