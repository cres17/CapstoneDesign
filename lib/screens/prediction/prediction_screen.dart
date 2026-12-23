import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/app_colors.dart';
import '../../constants/app_theme.dart';
import '../../providers/analysis_prediction_provider.dart';
import '../../services/nickname_service.dart';
import '../../services/prediction_storage_service.dart';
import '../../utils/date_label.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/hearts.dart';
import '../../widgets/state_message.dart';
import '../call_history_screen.dart' show NicknameLoader;

class PredictionScreen extends StatefulWidget {
  const PredictionScreen({
    super.key,
    this.loadNicknames = NicknameService.load,
  });

  final NicknameLoader loadNicknames;

  @override
  State<PredictionScreen> createState() => _PredictionScreenState();
}

class _PredictionScreenState extends State<PredictionScreen> {
  late final AnalysisPredictionProvider _results;
  List<Map<String, dynamic>>? _records;
  Map<String, String> _nicknames = {};
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    // 분석이나 예측이 끝나면 통화 쪽에서 알려 준다
    _results = context.read<AnalysisPredictionProvider>()..addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _results.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final records = await PredictionStorageService.loadPredictions();
    final nicknames = await widget.loadNicknames(
      records.map((record) => '${record['partner']}'),
    );
    if (!mounted) return;
    setState(() {
      // 새 결과가 맨 앞에 추가되면 그 결과를 보여 준다
      if (records.length != _records?.length) _selected = 0;
      _records = records;
      _nicknames = nicknames;
    });
  }

  Future<void> _clear() async {
    final confirmed = await confirmDelete(
      context,
      title: '예측 결과를 모두 지울까요?',
      message: '이 휴대폰에 저장된 호감도 예측 결과가 지워지고 되돌릴 수 없어요.',
    );
    if (!confirmed) return;
    await PredictionStorageService.clear();
    _results.notifyUpdate();
  }

  String _nameOf(Map<String, dynamic> record) =>
      _nicknames['${record['partner']}'] ?? NicknameService.unknown;

  static int? _scoreOf(Map<String, dynamic> record) =>
      int.tryParse('${record['result']}');

  @override
  Widget build(BuildContext context) {
    final records = _records;
    if (records == null || records.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('호감도 예측')),
        body:
            records == null
                ? const Center(child: CircularProgressIndicator())
                : const StateMessage(
                  icon: Icons.favorite_border_rounded,
                  title: '아직 예측 결과가 없어요',
                  description: '통화를 마치면 대화를 바탕으로 호감도를 예측해드려요.',
                ),
      );
    }
    final current = records[_selected];
    final score = _scoreOf(current);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('호감도 예측'),
        actions: [
          if (score != null && score != HeartGauge.baseline)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: _TrendBadge(rising: score > HeartGauge.baseline),
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: AppColors.lavender,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
            ),
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
            child: _CurrentResult(
              name: _nameOf(current),
              record: current,
              score: score,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 12, 0),
            child: Row(
              children: [
                Expanded(child: Text('지난 결과', style: text.titleMedium)),
                IconButton(
                  tooltip: '예측 결과 모두 지우기',
                  color: AppColors.sub,
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: _clear,
                ),
              ],
            ),
          ),
          if (records.length == 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Text('다음 통화부터 여기에 쌓여요.', style: text.bodySmall),
            ),
          for (var i = 0; i < records.length; i++)
            if (i != _selected)
              _PastResult(
                name: _nameOf(records[i]),
                record: records[i],
                score: _scoreOf(records[i]),
                onTap: () => setState(() => _selected = i),
              ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _TrendBadge extends StatelessWidget {
  const _TrendBadge({required this.rising});

  final bool rising;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
    decoration: ShapeDecoration(
      color: rising ? AppColors.rose : AppColors.primary,
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          rising ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          size: 18,
          color: Colors.white,
        ),
        const SizedBox(width: 4),
        Text(
          rising ? '상승' : '하락',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    ),
  );
}

class _CurrentResult extends StatelessWidget {
  const _CurrentResult({
    required this.name,
    required this.record,
    required this.score,
  });

  final String name;
  final Map<String, dynamic> record;
  final int? score;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final score = this.score;
    final processing = record['isProcessing'] == true;
    final outcome =
        processing
            ? '예측하고 있어요'
            : score == null
            ? '예측하지 못했어요'
            : score > HeartGauge.baseline
            ? '호감이 올랐어요!'
            : score < HeartGauge.baseline
            ? '호감이 내려갔어요'
            : '호감이 그대로예요';
    return Column(
      children: [
        Text(
          '$name님과의 대화,\n$outcome',
          textAlign: TextAlign.center,
          style: text.headlineSmall?.copyWith(fontSize: 25),
        ),
        const SizedBox(height: 6),
        Text(
          momentLabel(DateTime.tryParse('${record['date']}')),
          style: text.bodySmall,
        ),
        const SizedBox(height: 26),
        if (score != null) ...[
          Stack(
            clipBehavior: Clip.none,
            children: [
              HeartGauge(score: score),
              if (score > HeartGauge.baseline) ...const [
                Positioned(
                  top: -14,
                  right: 26,
                  child: MiniHeart(
                    size: 26,
                    color: AppColors.pinkSoft,
                    angle: 0.2,
                  ),
                ),
                Positioned(
                  top: 22,
                  right: 4,
                  child: MiniHeart(
                    size: 15,
                    color: Color(0xFFFFC1D4),
                    angle: -0.12,
                  ),
                ),
                Positioned(
                  top: -8,
                  left: 32,
                  child: MiniHeart(
                    size: 17,
                    color: Color(0xFFFFC1D4),
                    angle: -0.25,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 22),
          Text(
            '대화 내용만으로 예측한 점수예요. 실제 마음과 다를 수 있어요.',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(fontSize: 13.5),
          ),
        ] else if (processing)
          const Padding(
            padding: EdgeInsets.all(32),
            child: CircularProgressIndicator(color: AppColors.pink),
          )
        else
          Text(
            '${record['message'] ?? '결과를 만들지 못했어요.'}',
            textAlign: TextAlign.center,
            style: text.bodyMedium,
          ),
      ],
    );
  }
}

class _PastResult extends StatelessWidget {
  const _PastResult({
    required this.name,
    required this.record,
    required this.score,
    required this.onTap,
  });

  final String name;
  final Map<String, dynamic> record;
  final int? score;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final score = this.score;
    final change = (score ?? HeartGauge.baseline) - HeartGauge.baseline;
    final note =
        record['isProcessing'] == true
            ? '예측 중'
            : score == null
            ? '예측 실패'
            : change > 0
            ? '$change 올랐어요'
            : change < 0
            ? '${-change} 내렸어요'
            : '그대로예요';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              MiniHeart(size: 42, level: (score ?? 0) / 100),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$name님', style: text.titleSmall),
                    Text(
                      dayLabel(DateTime.tryParse('${record['date']}')),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                note,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: change > 0 ? AppColors.rose : AppColors.sub,
                ),
              ),
              if (score != null) ...[
                const SizedBox(width: 16),
                Text(
                  '$score',
                  style: const TextStyle(
                    fontFamily: AppTheme.numberFamily,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: AppColors.deepPurple,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
