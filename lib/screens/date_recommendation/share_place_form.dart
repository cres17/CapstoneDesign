import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/date_spot.dart';
import '../../services/daon_api.dart';
import '../../widgets/busy_button.dart';
import '../../widgets/place/place_cards.dart';

/// 함께 장소를 찾은 상대의 채팅방에 장소를 보낸다. 보내면 true를 돌려준다.
class SharePlaceForm extends StatefulWidget {
  const SharePlaceForm({
    super.key,
    required this.api,
    required this.spot,
    required this.partnerId,
    required this.partnerNickname,
  });

  final DaonApi api;
  final DateSpot spot;
  final int partnerId;
  final String partnerNickname;

  @override
  State<SharePlaceForm> createState() => _SharePlaceFormState();
}

class _SharePlaceFormState extends State<SharePlaceForm> {
  final _message = TextEditingController();
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final room = await widget.api.chatRoomWith(widget.partnerId);
      await widget.api.sharePlace(
        widget.spot,
        roomId: room.id,
        message: _message.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${widget.partnerNickname}님에게 공유하기',
          textAlign: TextAlign.center,
          style: text.titleLarge?.copyWith(fontSize: 22),
        ),
        const SizedBox(height: 4),
        Text(
          '둘만의 채팅방으로 보내요',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        const SizedBox(height: 16),
        PlaceSummary(spot: widget.spot),
        const SizedBox(height: 12),
        TextField(
          controller: _message,
          minLines: 1,
          maxLines: 3,
          maxLength: 2000,
          decoration: const InputDecoration(
            hintText: '함께 보낼 말 (선택)',
            counterText: '',
            fillColor: AppColors.lavender,
          ),
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.error),
            ),
          ),
          const SizedBox(height: 12),
        ],
        BusyButton(label: '보내기', busy: _sending, onPressed: _send),
      ],
    );
  }
}
