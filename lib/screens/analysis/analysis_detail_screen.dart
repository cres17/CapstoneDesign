import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';
import '../../models/analysis_summary.dart';
import '../../widgets/partner_avatar.dart';
import '../../widgets/soft/soft_motion.dart';
import '../../widgets/soft_card.dart';
import '../../widgets/speech_bubble.dart';
import '../../widgets/state_message.dart';

class AnalysisDetailScreen extends StatefulWidget {
  const AnalysisDetailScreen({
    super.key,
    required this.partner,
    required this.date,
    required this.summary,
    required this.conversation,
    this.mySpeaker = 'A',
    this.onMySpeakerChanged,
  });

  final String partner;
  final String date;
  final AnalysisSummary summary;
  final String conversation;

  /// 음성 인식이 나눈 발화자 중 나. 누가 나인지는 알 수 없어 사용자가 바꿀 수 있게 한다.
  final String mySpeaker;
  final ValueChanged<String>? onMySpeakerChanged;

  @override
  State<AnalysisDetailScreen> createState() => _AnalysisDetailScreenState();
}

class _AnalysisDetailScreenState extends State<AnalysisDetailScreen> {
  late String _mySpeaker = widget.mySpeaker;
  int _topic = 0;

  void _select(int topic) {
    if (topic == _topic || topic < 0) return;
    if (topic >= widget.summary.topics.length) return;
    HapticFeedback.selectionClick();
    setState(() => _topic = topic);
  }

  void _swapSpeakers() {
    setState(() => _mySpeaker = _mySpeaker == 'A' ? 'B' : 'A');
    widget.onMySpeakerChanged?.call(_mySpeaker);
  }

  void _showConversation() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder:
          (context) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.8,
            maxChildSize: 0.95,
            builder:
                (context, controller) => ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                  children: [
                    Text(
                      '대화 전체 내용',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    SelectableText(
                      widget.conversation,
                      style: const TextStyle(fontSize: 16, height: 1.7),
                    ),
                  ],
                ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topics = widget.summary.topics;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('대화 분석')),
      body: Column(
        children: [
          if (topics.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: _TopicTabs(
                titles: [for (final topic in topics) topic.title],
                selected: _topic,
                onSelected: _select,
              ),
            ),
          Expanded(
            child:
                topics.isEmpty
                    ? const StateMessage(
                      icon: Icons.sms_failed_outlined,
                      title: '분석 내용을 읽지 못했어요',
                      description: '아래에서 대화 전체 내용은 볼 수 있어요.',
                    )
                    : GestureDetector(
                      // 좌우로 밀어 다음 항목으로 넘긴다
                      onHorizontalDragEnd: (details) {
                        final speed = details.primaryVelocity ?? 0;
                        if (speed.abs() > 200) {
                          _select(_topic + (speed < 0 ? 1 : -1));
                        }
                      },
                      child: ListView(
                        key: ValueKey(_topic),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                            child: Text(
                              '${widget.partner}님과의 대화, ${widget.date}',
                              style: text.bodySmall,
                            ),
                          ),
                          for (final (index, review)
                              in topics[_topic].speakers.indexed) ...[
                            Appear.rise(
                              order: index,
                              child: SpeakerReviewCard(
                                review: review,
                                isMe: review.speaker == _mySpeaker,
                                order: index,
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextButton.icon(
                            onPressed: _swapSpeakers,
                            icon: const Icon(Icons.swap_horiz_rounded),
                            label: const Text('나와 상대가 바뀌어 있어요'),
                          ),
                        ],
                      ),
                    ),
          ),
          if (widget.conversation.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: TextButton(
                  onPressed: _showConversation,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('대화 전체 내용', style: TextStyle(fontSize: 16)),
                      Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TopicTabs extends StatelessWidget {
  const _TopicTabs({
    required this.titles,
    required this.selected,
    required this.onSelected,
  });

  final List<String> titles;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedAlign(
            alignment: Alignment(-1 + 2 * selected / (titles.length - 1), 0),
            duration: Duration(milliseconds: still ? 0 : 480),
            curve: const Cubic(0.3, 1.4, 0.4, 1),
            child: FractionallySizedBox(
              widthFactor: 1 / titles.length,
              heightFactor: 1,
              child: const DecoratedBox(
                decoration: ShapeDecoration(
                  gradient: AppColors.button,
                  shape: StadiumBorder(),
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (var i = 0; i < titles.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == selected,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      shape: const StadiumBorder(),
                      foregroundColor:
                          i == selected ? Colors.white : AppColors.sub,
                    ),
                    onPressed: () => onSelected(i),
                    child: Text(
                      titles[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// 한 사람의 발화 평가. 나는 오른쪽 보라, 상대는 왼쪽 분홍으로 구분한다.
class SpeakerReviewCard extends StatelessWidget {
  const SpeakerReviewCard({
    super.key,
    required this.review,
    required this.isMe,
    this.order = 0,
  });

  final SpeakerReview review;
  final bool isMe;

  /// 화면에 나타나는 차례
  final int order;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = isMe ? AppColors.primary : AppColors.rose;
    final header = [
      PersonBadge(size: 42, isMe: isMe),
      const SizedBox(width: 9),
      Text(
        isMe ? '나' : '상대',
        style: text.titleMedium?.copyWith(color: color),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          '발화자 ${review.speaker}',
          style: text.bodySmall?.copyWith(fontSize: 13.5),
        ),
      ),
    ];
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment:
                isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: isMe ? header.reversed.toList() : header,
          ),
          if (review.quote != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
              child: Appear.pop(
                // 말풍선 꼬리 쪽에서 튀어나온다
                origin: isMe ? Alignment.topRight : Alignment.topLeft,
                order: order + 2,
                child: SpeechBubble('“${review.quote}”', isMine: isMe),
              ),
            ),
          ],
          for (final (label, body) in [
            ('잘 드러난 부분', review.good),
            ('아쉬운 부분', review.lacking),
          ])
            if (body.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                label,
                style: text.titleSmall?.copyWith(color: color, fontSize: 14.5),
              ),
              const SizedBox(height: 2),
              Text(body, style: text.bodyLarge),
            ],
        ],
      ),
    );
  }
}
