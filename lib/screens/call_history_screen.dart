import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../models/relationship.dart';
import '../services/daon_api.dart';
import '../services/nickname_service.dart';
import '../widgets/busy_button.dart';
import '../widgets/partner_avatar.dart';
import '../widgets/relationship_steps.dart';
import '../widgets/soft/couple_stage.dart';
import '../widgets/soft/soft_motion.dart';
import '../widgets/soft_card.dart';
import '../widgets/state_message.dart';

typedef NicknameLoader =
    Future<Map<String, String>> Function(Iterable<String> userIds);

class CallHistoryScreen extends StatefulWidget {
  const CallHistoryScreen({
    super.key,
    this.api,
    this.loadNicknames = NicknameService.load,
  });

  final DaonApi? api;
  final NicknameLoader loadNicknames;

  @override
  State<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends State<CallHistoryScreen> {
  late final DaonApi _api = widget.api ?? DaonApi();
  List<Relationship>? _partners;
  Map<String, String> _nicknames = {};
  String? _error;
  int? _answering;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final partners = await _api.relationships();
      final nicknames = await widget.loadNicknames(
        partners.map((partner) => '${partner.partnerId}'),
      );
      if (!mounted) return;
      setState(() {
        _partners = partners;
        _nicknames = nicknames;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      // 이미 보이는 목록은 지우지 않는다
      if (_partners == null) {
        setState(() => _error = error.message);
      } else {
        _showMessage(error.message);
      }
    }
  }

  String _nameOf(Relationship partner) =>
      _nicknames['${partner.partnerId}'] ?? NicknameService.unknown;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _ask(Relationship partner) async {
    final agree = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
      ),
      builder:
          (_) => _AnswerSheet(name: _nameOf(partner), relationship: partner),
    );
    if (agree == null || !mounted) return;
    setState(() => _answering = partner.partnerId);
    try {
      await _api.answer(partner, agree: agree);
      if (!mounted) return;
      _showMessage(agree ? '동의했어요.' : '거절했어요. 목록에서 지웠습니다.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _answering = null);
    }
  }

  void _showPhoto(Relationship partner) {
    showDialog<void>(
      context: context,
      builder:
          (context) => Dialog(
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.6,
                  ),
                  child: ProfilePhoto(userId: partner.partnerId),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('닫기'),
                ),
              ],
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final partners = _partners;
    return TabPage(
      title: '통화내역',
      child:
          _error != null
              ? StateMessage.error(message: _error!, onRetry: _load)
              : partners == null
              ? const Center(child: CircularProgressIndicator())
              : partners.isEmpty
              ? const StateMessage(
                icon: Icons.schedule_rounded,
                title: '아직 통화내역이 없어요',
                description: '홈에서 상대방과 연결하면 여기에 기록돼요.',
              )
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: partners.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder:
                      (_, index) => Appear.rise(
                        key: ValueKey(partners[index].partnerId),
                        order: index,
                        child: _buildCard(partners[index]),
                      ),
                ),
              ),
    );
  }

  Widget _buildCard(Relationship partner) {
    final text = Theme.of(context).textTheme;
    final answer = partner.answerLabel;
    final photo = partner.photosVisible;
    final name = _nameOf(partner);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                button: photo,
                label: photo ? '$name 사진 크게 보기' : null,
                child: GestureDetector(
                  onTap: photo ? () => _showPhoto(partner) : null,
                  child: ProfileAvatar(
                    userId: photo ? partner.partnerId : null,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: text.titleMedium?.copyWith(fontSize: 19)),
                    Text('통화 ${partner.count}회', style: text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          RelationshipSteps(step: partner.step),
          const SizedBox(height: 14),
          Text(partner.guide, style: text.bodyMedium),
          if (answer != null) ...[
            const SizedBox(height: 14),
            BusyButton(
              label: answer,
              busy: _answering == partner.partnerId,
              onPressed: _answering == null ? () => _ask(partner) : null,
            ),
          ],
        ],
      ),
    );
  }
}

/// 사진 공개나 데이트에 동의할지 묻는 창. 닫으면 답하지 않은 것이다.
class _AnswerSheet extends StatelessWidget {
  const _AnswerSheet({required this.name, required this.relationship});

  final String name;
  final Relationship relationship;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CoupleWaiting(searching: false),
            const SizedBox(height: 4),
            Text(
              relationship.question,
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 6),
            Text(
              '${relationship.partnerAgreed ? '$name님은 이미 동의했어요.\n' : ''}'
              '거절하면 두 사람의 통화내역이 지워지고 되돌릴 수 없어요.',
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Squish(
                    child: FilledButton(
                      style: AppTheme.quietButton(
                        AppColors.lavender,
                        foreground: AppColors.error,
                      ),
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('거절'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Squish(
                    child: FilledButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Navigator.pop(context, true);
                      },
                      child: const Text('동의'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
