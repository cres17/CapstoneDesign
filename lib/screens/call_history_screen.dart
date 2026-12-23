import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../models/relationship.dart';
import '../services/auth_service.dart';
import '../services/daon_api.dart';
import '../services/nickname_service.dart';
import '../services/seen_steps.dart';
import '../widgets/busy_button.dart';
import '../widgets/partner_avatar.dart';
import '../widgets/photo_pager.dart';
import '../widgets/portrait_pair.dart';
import '../widgets/relationship_steps.dart';
import '../widgets/soft/soft_motion.dart';
import '../widgets/soft_card.dart';
import '../widgets/soft_sheet.dart';
import '../widgets/state_message.dart';
import 'chat/chat_screen.dart';
import 'milestone_screen.dart';

class CallHistoryScreen extends StatefulWidget {
  const CallHistoryScreen({
    super.key,
    this.api,
    this.loadNicknames = NicknameService.load,
    this.openChat = openChatRoom,
    this.onOpenPlaces,
  });

  final DaonApi? api;
  final NicknameLoader loadNicknames;

  /// 데이트에 서로 동의한 상대와의 채팅방을 연다.
  final ChatOpener openChat;

  /// 데이트 장소 탭으로 간다. 방금 데이트에 동의한 상대의 번호를 넘긴다.
  final ValueChanged<int>? onOpenPlaces;

  @override
  State<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends State<CallHistoryScreen> {
  late final DaonApi _api = widget.api ?? DaonApi();
  List<Relationship>? _partners;
  Map<String, String> _nicknames = {};
  MyPhoto _me = (userId: null, file: null);
  String? _error;
  int? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// 목록을 불러온다. 그사이 단계가 오른 상대가 있으면 그 순간을 먼저 보여 주고 true를 돌려준다.
  Future<bool> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final partners = await _api.relationships();
      final nicknames = await widget.loadNicknames(
        partners.map((partner) => '${partner.partnerId}'),
      );
      final me = await AuthService.myPhoto();
      // 화면을 떠났으면 보여 주지 못한 순간을 본 것으로 적지 않는다
      if (!mounted) return false;
      final advanced = await SeenSteps.update(partners);
      if (!mounted) return false;
      _nicknames = nicknames;
      _me = me;
      (Relationship, MilestoneChoice?)? last;
      for (final partner in advanced) {
        last = (partner, await _celebrate(partner));
        if (!mounted) return true;
      }
      // 돌아온 뒤에 바꿔야 길이 이어지는 것이 보인다
      setState(() => _partners = partners);
      switch (last) {
        case (final partner, MilestoneChoice.photo):
          _showPhoto(partner);
        case (final partner, MilestoneChoice.chat):
          unawaited(_openChat(partner));
        case (final partner, MilestoneChoice.places):
          widget.onOpenPlaces?.call(partner.partnerId);
        case _:
      }
      return last != null;
    } on ApiException catch (error) {
      if (!mounted) return false;
      // 이미 보이는 목록은 지우지 않는다
      if (_partners == null) {
        setState(() => _error = error.message);
      } else {
        _showMessage(error.message);
      }
      return false;
    }
  }

  Future<MilestoneChoice?> _celebrate(Relationship partner) =>
      Navigator.of(context, rootNavigator: true).push(
        PageRouteBuilder<MilestoneChoice>(
          fullscreenDialog: true,
          transitionDuration: const Duration(milliseconds: 320),
          pageBuilder:
              (_, _, _) => MilestoneScreen(
                me: _me,
                partnerId: partner.partnerId,
                partnerName: _nameOf(partner),
                step: partner.step,
              ),
          transitionsBuilder:
              (_, animation, _, child) =>
                  FadeTransition(opacity: animation, child: child),
        ),
      );

  String _nameOf(Relationship partner) =>
      _nicknames['${partner.partnerId}'] ?? NicknameService.unknown;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _ask(Relationship partner) async {
    final agree = await showSoftSheet<bool>(
      context,
      builder:
          (_) => _AnswerSheet(
            me: _me,
            name: _nameOf(partner),
            relationship: partner,
          ),
    );
    if (agree == null || !mounted) return;
    setState(() => _busy = partner.partnerId);
    try {
      await _api.answer(partner, agree: agree);
      if (!mounted) return;
      final advanced = await _load();
      if (!mounted || advanced) return;
      _showMessage(agree ? '동의했어요.' : '거절했어요. 목록에서 지웠습니다.');
    } on ApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _showPhoto(Relationship partner) => showPhotos(
    context,
    api: _api,
    userId: partner.partnerId,
    name: _nameOf(partner),
  );

  Future<void> _openChat(Relationship partner) async {
    setState(() => _busy = partner.partnerId);
    try {
      await widget.openChat(
        context,
        api: _api,
        partnerId: partner.partnerId,
        nickname: _nameOf(partner),
      );
    } on ApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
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
                // 카드의 다른 글과 합쳐지지 않게 따로 읽는다
                container: true,
                button: photo,
                label: photo ? '$name 사진 크게 보기' : null,
                child: GestureDetector(
                  onTap: photo ? () => _showPhoto(partner) : null,
                  child: ProfileAvatar(
                    userId: photo ? partner.partnerId : null,
                    veil: photo ? 0 : 1,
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
          const SizedBox(height: 10),
          RelationshipSteps(step: partner.step),
          const SizedBox(height: 14),
          Text(partner.guide, style: text.bodyMedium),
          if (answer != null || partner.canChat) ...[
            const SizedBox(height: 14),
            BusyButton(
              label: answer ?? '채팅하기',
              busy: _busy == partner.partnerId,
              onPressed:
                  _busy != null
                      ? null
                      : () =>
                          partner.canChat ? _openChat(partner) : _ask(partner),
            ),
          ],
        ],
      ),
    );
  }
}

/// 사진 공개나 데이트에 동의할지 묻는 창. 닫으면 답하지 않은 것이다.
class _AnswerSheet extends StatelessWidget {
  const _AnswerSheet({
    required this.me,
    required this.name,
    required this.relationship,
  });

  final MyPhoto me;
  final String name;
  final Relationship relationship;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final portrait =
        relationship.photosVisible ? Portrait.open : Portrait.hidden;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 190,
          child: PortraitPair(
            me: me,
            partnerId: relationship.partnerId,
            partnerName: name,
            mine: portrait,
            theirs: portrait,
          ),
        ),
        const SizedBox(height: 14),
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
    );
  }
}
