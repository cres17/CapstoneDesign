import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/app_colors.dart';
import '../../models/analysis_summary.dart';
import '../../providers/analysis_prediction_provider.dart';
import '../../services/analysis_storage_service.dart';
import '../../services/nickname_service.dart';
import '../../utils/date_label.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/soft_card.dart';
import '../../widgets/state_message.dart';
import '../call_history_screen.dart' show NicknameLoader;
import 'analysis_detail_screen.dart';

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({
    super.key,
    this.storage,
    this.loadNicknames = NicknameService.load,
  });

  final AnalysisStorageService? storage;
  final NicknameLoader loadNicknames;

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  late final AnalysisStorageService _storage =
      widget.storage ?? AnalysisStorageService();
  late final AnalysisPredictionProvider _results;
  List<Map<String, dynamic>>? _records;
  Map<String, String> _nicknames = {};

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
    final records = await _storage.loadAnalyses();
    final nicknames = await widget.loadNicknames(
      records.map((record) => '${record['partner']}'),
    );
    if (!mounted) return;
    setState(() {
      _records = records;
      _nicknames = nicknames;
    });
  }

  Future<void> _clear() async {
    final confirmed = await confirmDelete(
      context,
      title: '분석 결과를 모두 지울까요?',
      message: '이 휴대폰에 저장된 대화 내용과 분석 결과가 지워지고 되돌릴 수 없어요.',
    );
    if (!confirmed) return;
    await _storage.clear();
    _results.notifyUpdate();
  }

  void _open(Map<String, dynamic> record, String partner) {
    final conversation = '${record['conversation'] ?? ''}';
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder:
            (_) => AnalysisDetailScreen(
              partner: partner,
              date: dateTimeLabel(DateTime.tryParse('${record['date']}')),
              summary: AnalysisSummary.parse(
                record['summary'],
                conversation: conversation,
              ),
              conversation: conversation,
              mySpeaker: '${record['mySpeaker'] ?? 'A'}',
              onMySpeakerChanged:
                  (speaker) => _storage.setMySpeaker(record, speaker),
            ),
      ),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final records = _records;
    return Scaffold(
      appBar: AppBar(
        title: const Text('대화 분석'),
        actions: [
          if (records != null && records.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                tooltip: '분석 결과 모두 지우기',
                color: AppColors.sub,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: _clear,
              ),
            ),
        ],
      ),
      body:
          records == null
              ? const Center(child: CircularProgressIndicator())
              : records.isEmpty
              ? const StateMessage(
                icon: Icons.sms_outlined,
                title: '아직 분석한 대화가 없어요',
                description: '통화를 마치면 주제탐색, 자아노출, 경청협력으로 나눠 분석해드려요.',
              )
              : ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                itemCount: records.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (_, index) => _buildCard(records[index]),
              ),
    );
  }

  Widget _buildCard(Map<String, dynamic> record) {
    final text = Theme.of(context).textTheme;
    final partner =
        _nicknames['${record['partner']}'] ?? NicknameService.unknown;
    if (record['isProcessing'] == true) {
      return SoftCard(
        child: Row(
          children: [
            const SizedBox.square(
              dimension: 30,
              child: CircularProgressIndicator(strokeWidth: 3.5),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('최근 대화 분석 중', style: text.titleMedium),
                  Text('완료되면 자동으로 결과가 표시돼요', style: text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final failed = record['failed'] == true;
    return SoftCard(
      onTap: failed ? null : () => _open(record, partner),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(partner, style: text.titleMedium?.copyWith(fontSize: 19)),
                Text(
                  dateTimeLabel(DateTime.tryParse('${record['date']}')),
                  style: text.bodySmall,
                ),
                if (failed) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${record['message'] ?? '분석하지 못했어요.'}',
                    style: text.bodyMedium?.copyWith(color: AppColors.rose),
                  ),
                ],
              ],
            ),
          ),
          if (!failed) ...[
            const SizedBox(width: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 46),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                textStyle: text.labelLarge?.copyWith(fontSize: 15),
              ),
              onPressed: () => _open(record, partner),
              child: const Text('자세히 보기'),
            ),
          ],
        ],
      ),
    );
  }
}
