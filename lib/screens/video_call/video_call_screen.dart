import 'dart:async';
import 'dart:convert';

import 'package:capstone_porj/config/app_config.dart';
import 'package:capstone_porj/providers/analysis_prediction_provider.dart';
import 'package:capstone_porj/screens/video_call/loading_screen.dart';
import 'package:capstone_porj/services/api_auth.dart';
import 'package:capstone_porj/services/auth_service.dart';
import 'package:capstone_porj/services/call_analysis_job.dart';
import 'package:capstone_porj/services/partner_finder.dart';
import 'package:capstone_porj/widgets/face_mask_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../constants/app_colors.dart';
import '../../constants/app_theme.dart';
import '../../services/permission_service.dart';
import '../../services/recorder_service.dart';
import '../../services/signaling_service.dart';
import '../../services/webrtc_face_detection.dart';
import '../../utils/app_log.dart';
import '../../widgets/daon_logo.dart';
import '../../widgets/state_message.dart';

enum CallPhase {
  /// 권한 확인과 서버 연결
  preparing,

  /// 상대를 기다리는 중
  matching,

  /// 상대가 정해져 영상을 연결하는 중
  connecting,

  inCall,

  /// 종료 버튼을 눌렀거나 상대가 끊어 마무리하는 중
  ending,

  error,
}

class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({super.key});

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  static const _connectTimeout = Duration(seconds: 30);

  final SignalingService _signaling = SignalingService();
  final RecorderService _recorder = RecorderService();
  final WebRTCFaceDetection _faceDetection = WebRTCFaceDetection();
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  final GlobalKey _remoteBoundaryKey = GlobalKey();

  late final Future<void> _renderersReady = _initRenderers();
  late final StreamSubscription<DetectedFrame> _frameSubscription;
  PartnerFinder? _partnerFinder;
  Timer? _connectTimer;

  CallPhase _phase = CallPhase.preparing;
  String _errorMessage = '';
  DetectedFrame? _frame;
  int? _partnerId;
  bool _isMicMuted = false;
  bool _isRecording = false;
  Timer? _clock;
  int _callSeconds = 0;

  @override
  void initState() {
    super.initState();
    _frameSubscription = _faceDetection.frames.listen(_showFrame);
    _signaling
      ..onLocalStream = _showLocalStream
      ..onRemoteStream = _onRemoteStream
      ..onConnectionStateChange = _onConnectionState
      ..onIncomingCall = _onIncomingCall
      ..onCallEnded = _onPartnerEnded;
    _start();
  }

  @override
  void dispose() {
    _partnerFinder?.cancel();
    _connectTimer?.cancel();
    _clock?.cancel();
    _frameSubscription.cancel();
    _frame?.image.dispose();
    unawaited(_faceDetection.dispose());
    unawaited(_recorder.dispose());
    unawaited(_releaseCall());
    super.dispose();
  }

  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
  }

  Future<void> _releaseCall() async {
    _signaling.disconnect();
    try {
      await _renderersReady;
      _localRenderer.srcObject = null;
      _remoteRenderer.srcObject = null;
      await _signaling.cleanUp();
      await _localRenderer.dispose();
      await _remoteRenderer.dispose();
    } catch (error) {
      appLog('[VideoCall] 정리 실패: ${error.runtimeType}');
    }
  }

  void _setPhase(CallPhase phase) {
    if (mounted) setState(() => _phase = phase);
  }

  void _fail(String message) {
    _partnerFinder?.cancel();
    _connectTimer?.cancel();
    // 오류 화면에서는 카메라를 끄고 다른 사람과 매칭되지 않게 한다
    _signaling.disconnect();
    unawaited(_signaling.cleanUp());
    if (!mounted) return;
    setState(() {
      _phase = CallPhase.error;
      _errorMessage = message;
    });
  }

  /// 권한 확인 → 서버 연결 → 상대 찾기 → 통화 연결.
  Future<void> _start() async {
    try {
      await _renderersReady;
      if (!await PermissionService.requestVideoCallPermissions()) {
        _fail('카메라와 마이크 권한을 허용해야 통화할 수 있어요.');
        return;
      }
      final myUserId = int.tryParse(await AuthService.getUserId() ?? '');
      if (myUserId == null) {
        _fail('로그인 정보가 없습니다. 다시 로그인해주세요.');
        return;
      }
      if (!mounted) return;
      await _signaling.createLocalStream();
      // 기다리는 동안 화면을 닫았으면 방금 켠 카메라를 다시 끈다
      if (!mounted) return unawaited(_signaling.cleanUp());
      await _signaling.connect(AppConfig.serverUrl);
      if (!mounted) return _signaling.disconnect();

      _setPhase(CallPhase.matching);
      final finder = _partnerFinder = PartnerFinder();
      final partnerId = await finder.find();
      // 찾는 동안 전화가 먼저 걸려 왔으면 취소되어 null이다
      if (partnerId == null || !mounted || _phase != CallPhase.matching) return;
      _partnerId = partnerId;
      _beginConnecting();
      // id가 작은 쪽만 전화를 걸고, 큰 쪽은 기다린다
      if (myUserId < partnerId) await _signaling.startCall(partnerId);
    } on MatchException catch (error) {
      _fail(error.message);
    } on SignalingException catch (error) {
      _fail(error.message);
    } catch (error) {
      appLog('[VideoCall] 연결 실패: ${error.runtimeType}');
      _fail('통화를 준비하지 못했어요. 잠시 후 다시 시도해주세요.');
    }
  }

  Future<void> _retry() async {
    _setPhase(CallPhase.preparing);
    _partnerId = null;
    await _start();
  }

  void _beginConnecting() {
    _setPhase(CallPhase.connecting);
    _connectTimer?.cancel();
    _connectTimer = Timer(_connectTimeout, () {
      if (_phase == CallPhase.connecting) _fail('상대와 연결하지 못했어요. 다시 시도해주세요.');
    });
  }

  Future<void> _onIncomingCall(String callerId) async {
    final canAccept =
        _phase == CallPhase.matching || _phase == CallPhase.connecting;
    if (!mounted || !canAccept) return;
    _partnerFinder?.cancel();
    _partnerId = int.tryParse(callerId);
    _beginConnecting();
    try {
      await _signaling.acceptCall(callerId);
    } catch (error) {
      appLog('[VideoCall] 수락 실패: ${error.runtimeType}');
      _fail('상대와 연결하지 못했어요. 다시 시도해주세요.');
    }
  }

  void _showLocalStream(MediaStream stream) {
    if (mounted) setState(() => _localRenderer.srcObject = stream);
  }

  void _onRemoteStream(MediaStream stream) {
    if (!mounted) return;
    setState(() => _remoteRenderer.srcObject = stream);
    // 소리와 영상 트랙이 각각 도착하므로 처음 한 번만 통화를 시작한다
    if (_phase != CallPhase.connecting) return;
    _connectTimer?.cancel();
    _setPhase(CallPhase.inCall);
    _faceDetection.start(_remoteBoundaryKey);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _callSeconds++);
    });
    unawaited(_startRecording());
  }

  Future<void> _startRecording() async {
    try {
      await _recorder.start();
      await _recorder.setPaused(_isMicMuted);
      if (mounted) setState(() => _isRecording = true);
    } catch (error) {
      // 녹음하지 못해도 통화는 계속한다. 분석 화면에는 녹음이 없다고 표시된다
      appLog('[VideoCall] 녹음 시작 실패: ${error.runtimeType}');
    }
  }

  void _onConnectionState(RTCPeerConnectionState state) {
    final lost =
        state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
        state == RTCPeerConnectionState.RTCPeerConnectionStateClosed;
    if (!lost) return;
    if (_phase == CallPhase.inCall) {
      _finishCall();
    } else if (_phase == CallPhase.connecting) {
      _fail('상대와 연결하지 못했어요. 다시 시도해주세요.');
    }
  }

  void _onPartnerEnded() {
    if (_phase == CallPhase.connecting) {
      _fail('상대가 통화를 끊었어요.');
    } else {
      _finishCall(notifyPartner: false);
    }
  }

  void _showFrame(DetectedFrame frame) {
    if (!mounted) {
      frame.image.dispose();
      return;
    }
    final previous = _frame;
    setState(() => _frame = frame);
    previous?.image.dispose();
  }

  /// 통화를 마치고 메인으로 돌아간다. 분석은 화면과 관계없이 이어진다.
  Future<void> _finishCall({bool notifyPartner = true}) async {
    if (!mounted || _phase != CallPhase.inCall) return;
    _setPhase(CallPhase.ending);
    final navigator = Navigator.of(context);
    final results = context.read<AnalysisPredictionProvider>();
    final partner = _partnerId?.toString();

    if (notifyPartner) _signaling.sendEndCall();
    _clock?.cancel();
    _faceDetection.stop();
    final audioPath = await _recorder.stop();
    if (partner != null) {
      await _saveCallHistory(partner);
      unawaited(
        CallAnalysisJob.standard(
          onChanged: results.notifyUpdate,
        ).run(audioPath, partner),
      );
    }
    if (mounted) {
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const LoadingScreen()),
      );
    }
  }

  Future<void> _saveCallHistory(String partnerId) async {
    try {
      final response = await http
          .post(
            Uri.parse('${AppConfig.serverUrl}/api/call-history'),
            headers: await ApiAuth.headers(),
            body: jsonEncode({'partner_id': partnerId}),
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        appLog('[VideoCall] 통화내역 저장 실패: ${response.statusCode}');
      }
    } catch (error) {
      appLog('[VideoCall] 통화내역 저장 실패: ${error.runtimeType}');
    }
  }

  void _toggleMic() {
    setState(() => _isMicMuted = !_isMicMuted);
    _signaling.setMicMuted(_isMicMuted);
    unawaited(_recorder.setPaused(_isMicMuted));
  }

  @override
  Widget build(BuildContext context) {
    final busy = _phase == CallPhase.inCall || _phase == CallPhase.ending;
    return PopScope(
      // 통화 중 뒤로 가기는 통화 종료와 같다. 그냥 닫으면 상대에게 종료가 전달되지 않는다
      canPop: !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finishCall();
      },
      child: Scaffold(
        backgroundColor: busy ? AppColors.night : AppColors.lavender,
        body: switch (_phase) {
          CallPhase.error => _buildError(),
          CallPhase.inCall || CallPhase.ending => _buildCall(),
          _ => _buildWaiting(),
        },
      ),
    );
  }

  Widget _buildWaiting() {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox.square(
                      dimension: 176,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: CircularProgressIndicator(
                              strokeWidth: 5,
                              backgroundColor: AppColors.lilac,
                            ),
                          ),
                          DaonBadge(size: 148),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        switch (_phase) {
                          CallPhase.matching => '대화할 상대를 찾고 있어요',
                          CallPhase.connecting => '상대와 연결하고 있어요',
                          _ => '통화를 준비하고 있어요',
                        },
                        textAlign: TextAlign.center,
                        style: text.headlineSmall,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '서로의 얼굴은 가려진 채 시작해요. 통화는 대화 분석을 위해 녹음되고, 분석이 끝나면 녹음 파일을 지워요.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: AppTheme.quietButton(Colors.white),
                onPressed: () => Navigator.pop(context),
                child: const Text('취소'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: StateMessage(
              icon: Icons.videocam_off_outlined,
              title: '통화를 시작하지 못했어요',
              description: _errorMessage,
              actionLabel: '다시 시도',
              onAction: _retry,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('돌아가기'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  String get _callStatus {
    final minutes = (_callSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_callSeconds % 60).toString().padLeft(2, '0');
    final recording =
        !_isRecording
            ? ''
            : _isMicMuted
            ? '  녹음 멈춤'
            : '  녹음 중';
    return '$minutes:$seconds$recording';
  }

  Widget _buildCall() {
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              // 얼굴 감지에 쓸 원본 영상. 바로 위의 FaceMaskOverlay가 항상 덮는다
              Positioned.fill(
                child: RepaintBoundary(
                  key: _remoteBoundaryKey,
                  child: RTCVideoView(_remoteRenderer),
                ),
              ),
              Positioned.fill(child: FaceMaskOverlay(frame: _frame)),
              Positioned.fill(
                child: SafeArea(
                  bottom: false,
                  minimum: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _CallStatus(
                        label: _callStatus,
                        recording: _isRecording && !_isMicMuted,
                      ),
                      Container(
                        width: 112,
                        height: 152,
                        decoration: BoxDecoration(
                          color: AppColors.nightButton,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: RTCVideoView(
                            _localRenderer,
                            mirror: true,
                            objectFit:
                                RTCVideoViewObjectFit
                                    .RTCVideoViewObjectFitCover,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CallButton(
                  icon:
                      _isMicMuted ? Icons.mic_off_rounded : Icons.mic_none_rounded,
                  label: _isMicMuted ? '마이크 켜기' : '마이크 끄기',
                  background:
                      _isMicMuted ? Colors.white : AppColors.nightButton,
                  foreground: _isMicMuted ? AppColors.night : Colors.white,
                  onPressed: _toggleMic,
                ),
                _CallButton(
                  icon: Icons.call_end_rounded,
                  label: '통화 종료',
                  size: 68,
                  background: AppColors.hangUp,
                  onPressed: _phase == CallPhase.inCall ? _finishCall : null,
                ),
                _CallButton(
                  icon: Icons.cameraswitch_outlined,
                  label: '카메라 전환',
                  onPressed: _signaling.switchCamera,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CallStatus extends StatelessWidget {
  const _CallStatus({required this.label, required this.recording});

  final String label;
  final bool recording;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: const ShapeDecoration(
      color: Color(0x99000000),
      shape: StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (recording) ...[
          const Icon(Icons.circle, size: 9, color: Color(0xFFFF6B84)),
          const SizedBox(width: 7),
        ],
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.white)),
      ],
    ),
  );
}

class _CallButton extends StatelessWidget {
  const _CallButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 58,
    this.background = AppColors.nightButton,
    this.foreground = Colors.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 68,
          child: Center(
            child: IconButton(
              tooltip: label,
              style: IconButton.styleFrom(
                fixedSize: Size.square(size),
                backgroundColor: background,
                foregroundColor: foreground,
                disabledBackgroundColor: background.withValues(alpha: 0.5),
              ),
              icon: Icon(icon, size: 28),
              onPressed: onPressed,
            ),
          ),
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: Colors.white),
          ),
        ),
      ],
    );
  }
}
