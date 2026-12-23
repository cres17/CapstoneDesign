import 'dart:async';

import 'package:capstone_porj/services/api_auth.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../utils/app_log.dart';

class SignalingException implements Exception {
  const SignalingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 통화 화면 하나의 Socket.IO 신호 교환과 WebRTC 연결.
///
/// 화면마다 새로 만들고, 화면을 닫을 때 [cleanUp]과 [disconnect]를 부른다.
class SignalingService {
  static const Map<String, dynamic> _configuration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
    ],
  };

  io.Socket? _socket;
  RTCPeerConnection? _peer;
  MediaStream? _localStream;
  RTCSessionDescription? _pendingOffer;
  String? _partnerId;

  // 상대의 ICE 후보는 원격 설명보다 먼저 올 수 있다. 그때까지 모아 두지 않으면 연결이 실패할 수 있다
  bool _hasRemoteDescription = false;
  final List<RTCIceCandidate> _pendingCandidates = [];

  void Function(MediaStream stream)? onLocalStream;
  void Function(MediaStream stream)? onRemoteStream;
  void Function(RTCPeerConnectionState state)? onConnectionStateChange;
  void Function(String callerId)? onIncomingCall;
  void Function()? onCallEnded;

  /// 서버에 연결하고 통화를 받을 수 있게 등록한다. 연결하지 못하면 [SignalingException].
  Future<void> connect(String serverUrl) async {
    disconnect();
    // 서버는 연결 시 보낸 토큰으로 사용자를 확인한다
    final token = await ApiAuth.token();
    final socket = io.io(
      serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token ?? ''})
          .disableAutoConnect()
          .enableForceNew()
          .build(),
    );
    _socket = socket;

    final connected = Completer<void>();
    socket.on('connect', (_) {
      // 잠시 끊겼다가 다시 연결되어도 등록한다
      socket.emit('register');
      if (!connected.isCompleted) connected.complete();
    });
    socket.on('connect_error', (error) {
      appLog('[Signaling] 연결 오류');
      if (connected.isCompleted) return;
      connected.completeError(
        SignalingException(
          '$error'.contains('unauthorized')
              ? '로그인이 만료되었습니다. 다시 로그인해주세요.'
              : '서버에 연결할 수 없습니다. 잠시 후 다시 시도해주세요.',
        ),
      );
    });
    socket.on('incomingCall', _handleIncomingCall);
    socket.on('callAnswered', _handleAnswer);
    socket.on('ice-candidate', _handleCandidate);
    socket.on('callEnded', (_) => onCallEnded?.call());
    socket.connect();

    await connected.future.timeout(
      const Duration(seconds: 10),
      onTimeout:
          () =>
              throw const SignalingException(
                '서버에 연결할 수 없습니다. 잠시 후 다시 시도해주세요.',
              ),
    );
  }

  void disconnect() {
    final socket = _socket;
    _socket = null;
    socket?.clearListeners();
    socket?.dispose();
  }

  Future<MediaStream> createLocalStream() async {
    final stream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': {
        'mandatory': {
          'minWidth': '640',
          'minHeight': '480',
          'minFrameRate': '30',
        },
        'facingMode': 'user',
        'optional': [],
      },
    });
    _localStream = stream;
    onLocalStream?.call(stream);
    return stream;
  }

  Future<void> startCall(int partnerId) async {
    if (_peer != null) return;
    _partnerId = '$partnerId';
    try {
      final peer = await _createPeer();
      await _addLocalTracks(peer);
      final offer = await peer.createOffer();
      await peer.setLocalDescription(offer);
      _socket?.emit('call', {'callee': partnerId, 'offer': offer.toMap()});
    } catch (_) {
      await _closePeer();
      rethrow;
    }
  }

  Future<void> acceptCall(String callerId) async {
    final offer = _pendingOffer;
    if (_peer != null || offer == null) return;
    _partnerId = callerId;
    _socket?.emit('acceptCall', {'caller': callerId});
    try {
      final peer = await _createPeer();
      await _setRemoteDescription(peer, offer);
      await _addLocalTracks(peer);
      final answer = await peer.createAnswer();
      await peer.setLocalDescription(answer);
      _socket?.emit('callAnswered', {
        'caller': callerId,
        'answer': answer.toMap(),
      });
    } catch (_) {
      await _closePeer();
      rethrow;
    }
  }

  /// 상대에게 통화 종료를 알린다. 연결은 [cleanUp]에서 정리한다.
  void sendEndCall() {
    if (_partnerId != null) _socket?.emit('endCall', {'target': _partnerId});
  }

  void setMicMuted(bool muted) {
    for (final track in _localStream?.getAudioTracks() ?? const []) {
      track.enabled = !muted;
    }
  }

  Future<void> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? const [];
    if (tracks.isNotEmpty) await Helper.switchCamera(tracks.first);
  }

  /// 연결을 닫고 카메라와 마이크를 놓아준다.
  Future<void> cleanUp() async {
    final stream = _localStream;
    _localStream = null;
    await _closePeer();
    if (stream == null) return;
    try {
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
    } catch (error) {
      appLog('[Signaling] 로컬 스트림 정리 실패: ${error.runtimeType}');
    }
  }

  Future<void> _closePeer() async {
    final peer = _peer;
    _peer = null;
    _partnerId = null;
    _pendingOffer = null;
    _hasRemoteDescription = false;
    _pendingCandidates.clear();
    if (peer == null) return;
    // 직접 닫을 때 생기는 closed 상태를 통화 끊김으로 처리하지 않게 한다
    peer.onConnectionState = null;
    peer.onIceCandidate = null;
    peer.onTrack = null;
    try {
      await peer.close();
    } catch (error) {
      appLog('[Signaling] 연결 정리 실패: ${error.runtimeType}');
    }
  }

  Future<RTCPeerConnection> _createPeer() async {
    final peer = await createPeerConnection(_configuration);
    _peer = peer;
    peer.onTrack = (event) {
      if (event.streams.isNotEmpty) onRemoteStream?.call(event.streams.first);
    };
    peer.onIceCandidate = (candidate) {
      _socket?.emit('ice-candidate', {
        'target': _partnerId,
        'candidate': candidate.toMap(),
      });
    };
    peer.onConnectionState = (state) {
      appLog('[Signaling] 연결 상태: ${state.name}');
      onConnectionStateChange?.call(state);
    };
    return peer;
  }

  Future<void> _addLocalTracks(RTCPeerConnection peer) async {
    final stream = _localStream ?? await createLocalStream();
    for (final track in stream.getTracks()) {
      await peer.addTrack(track, stream);
    }
  }

  void _handleIncomingCall(dynamic data) {
    // 이미 연결 중이면 다른 사람의 통화를 받지 않는다
    if (data is! Map || _peer != null) return;
    final offer = _description(data['offer']);
    final caller = data['caller']?.toString();
    if (offer == null || caller == null) return;
    _pendingOffer = offer;
    onIncomingCall?.call(caller);
  }

  Future<void> _handleAnswer(dynamic data) async {
    final peer = _peer;
    final answer = data is Map ? _description(data['answer']) : null;
    if (peer == null || answer == null || _hasRemoteDescription) return;
    try {
      await _setRemoteDescription(peer, answer);
    } catch (error) {
      appLog('[Signaling] 응답 처리 실패: ${error.runtimeType}');
    }
  }

  Future<void> _handleCandidate(dynamic data) async {
    final raw = data is Map ? data['candidate'] : null;
    if (raw is! Map || raw['candidate'] == null) return;
    final candidate = RTCIceCandidate(
      raw['candidate'] as String?,
      raw['sdpMid'] as String?,
      raw['sdpMLineIndex'] as int?,
    );
    final peer = _peer;
    if (peer == null || !_hasRemoteDescription) {
      _pendingCandidates.add(candidate);
      return;
    }
    await _addCandidate(peer, candidate);
  }

  Future<void> _setRemoteDescription(
    RTCPeerConnection peer,
    RTCSessionDescription description,
  ) async {
    await peer.setRemoteDescription(description);
    _hasRemoteDescription = true;
    final candidates = List.of(_pendingCandidates);
    _pendingCandidates.clear();
    for (final candidate in candidates) {
      await _addCandidate(peer, candidate);
    }
  }

  Future<void> _addCandidate(
    RTCPeerConnection peer,
    RTCIceCandidate candidate,
  ) async {
    try {
      await peer.addCandidate(candidate);
    } catch (error) {
      appLog('[Signaling] ICE 후보 추가 실패: ${error.runtimeType}');
    }
  }

  static RTCSessionDescription? _description(dynamic raw) {
    if (raw is! Map) return null;
    final sdp = raw['sdp'];
    final type = raw['type'];
    return sdp is String && type is String
        ? RTCSessionDescription(sdp, type)
        : null;
  }
}
