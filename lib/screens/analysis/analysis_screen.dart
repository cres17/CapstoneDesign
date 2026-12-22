import 'package:capstone_porj/screens/analysis/analysis_detail_screen.dart';
import 'package:capstone_porj/services/nickname_service.dart';
import 'package:flutter/material.dart';
import '../../services/analysis_storage_service.dart';
import '../../widgets/failed_call_card.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:capstone_porj/providers/analysis_prediction_provider.dart';

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({Key? key}) : super(key: key);

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  List<Map<String, dynamic>> _analysisData = [];
  Map<String, String> _userIdToNickname = {}; // userId → 닉네임 매핑
  late final AnalysisPredictionProvider _results;

  @override
  void initState() {
    super.initState();
    // 분석이나 예측이 끝나면 통화 쪽에서 알려 준다
    _results = context.read<AnalysisPredictionProvider>()..addListener(_loadAnalysis);
    _loadAnalysis();
  }

  @override
  void dispose() {
    _results.removeListener(_loadAnalysis);
    super.dispose();
  }

  Future<void> _loadAnalysis() async {
    final storage = AnalysisStorageService();
    final data = await storage.loadAnalyses();

    // userId 목록 추출
    final userIds = data.map((e) => e['partner'].toString()).toSet();
    final nicknameMap = await NicknameService.load(userIds);
    if (!mounted) return;

    setState(() {
      _analysisData = data;
      _userIdToNickname = nicknameMap;
    });
  }

  // 분석 데이터 전체 삭제 함수
  Future<void> _clearAnalysisData() async {
    await AnalysisStorageService().clear();
    _results.notifyUpdate();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('대화 분석'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: '분석 데이터 전체 삭제',
            onPressed: _clearAnalysisData,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child:
            _analysisData.isEmpty
                ? const Center(child: Text('분석된 대화가 없습니다.'))
                : Column(
                  children: [
                    if (_analysisData.any((a) => a['isProcessing'] == true))
                      Card(
                        color: Colors.grey[200],
                        margin: const EdgeInsets.only(bottom: 16),
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: ListTile(
                          leading: const CircularProgressIndicator(),
                          title: const Text(
                            '최근 대화 분석중...',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: const Text('분석이 완료되면 자동으로 결과가 표시됩니다.'),
                        ),
                      ),
                    Expanded(
                      child: ListView.builder(
                        itemCount:
                            _analysisData
                                .where((a) => a['isProcessing'] != true)
                                .length,
                        itemBuilder: (context, index) {
                          final filtered =
                              _analysisData
                                  .where((a) => a['isProcessing'] != true)
                                  .toList();
                          final analysis = filtered[index];
                          final partnerId = analysis['partner'].toString();
                          final partnerNickname =
                              _userIdToNickname[partnerId] ?? NicknameService.unknown;
                          if (analysis['failed'] == true) {
                            return FailedCallCard(
                              partner: partnerNickname,
                              message: '${analysis['message']}',
                            );
                          }
                          // summary가 Map<String, Map<String, Map<String, String>>> 형태로 저장되어 있다고 가정
                          final summary = analysis['summary'];
                          Map<String, Map<String, Map<String, String>>>
                          summaryMap = {};
                          if (summary is Map) {
                            summaryMap = summary.map(
                              (k, v) => MapEntry(
                                k.toString(),
                                (v as Map).map(
                                  (kk, vv) => MapEntry(
                                    kk.toString(),
                                    (vv as Map).map(
                                      (kkk, vvv) => MapEntry(
                                        kkk.toString(),
                                        vvv.toString(),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          } else if (summary is String) {
                            try {
                              final parsed = jsonDecode(summary);
                              if (parsed is Map) {
                                summaryMap = parsed.map(
                                  (k, v) => MapEntry(
                                    k.toString(),
                                    (v as Map).map(
                                      (kk, vv) => MapEntry(
                                        kk.toString(),
                                        (vv as Map).map(
                                          (kkk, vvv) => MapEntry(
                                            kkk.toString(),
                                            vvv.toString(),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }
                            } catch (_) {}
                          }
                          return AnalysisCard(
                            partner: partnerNickname,
                            date: analysis['date'] ?? '',
                            summaryMap: summaryMap,
                            conversation: analysis['conversation'] ?? '',
                          );
                        },
                      ),
                    ),
                  ],
                ),
      ),
    );
  }
}

class AnalysisCard extends StatelessWidget {
  final String date;
  final String partner;
  final Map<String, Map<String, Map<String, String>>> summaryMap;
  final String conversation;

  const AnalysisCard({
    Key? key,
    required this.date,
    required this.partner,
    required this.summaryMap,
    required this.conversation,
  }) : super(key: key);

  String get formattedDate {
    try {
      final dt = DateTime.parse(date).toLocal();
      return DateFormat('yyyy-MM-dd HH:mm').format(dt);
    } catch (_) {
      return date;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        title: Text(
          partner,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(formattedDate),
        trailing: TextButton(
          child: const Text('자세히 보기 >'),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder:
                    (_) => AnalysisDetailScreen(
                      partner: partner,
                      date: formattedDate,
                      summaryMap: summaryMap,
                      conversation: conversation,
                    ),
              ),
            );
          },
        ),
      ),
    );
  }
}
