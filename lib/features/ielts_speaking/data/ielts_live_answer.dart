import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/voice_auth.dart';
import '../../../core/config/voice_session.dart';
import '../../realtime/voice/conversation_context.dart';
import '../../realtime/voice/websocket_voice_transport.dart';

final ieltsCaptionFactoryProvider = Provider((ref) {
  final token = ref.watch(voiceChatTokenProvider);
  final session = ref.watch(voiceSessionProvider);
  return () => WebsocketVoiceTransport(
    AppConfig.instance.apiBaseUrl,
    token: token,
    session: session,
  );
});

/// Preview only. Never send an end command that would trigger a chat reply.
/// The complete recording remains the source for assessment.
class IeltsLiveAnswer {
  IeltsLiveAnswer(this._create, this._caption, this._submit, this.pause);
  final WebsocketVoiceTransport Function() _create;
  final void Function(String) _caption;
  final void Function() _submit;
  final Duration pause;
  WebsocketVoiceTransport? _socket;
  StreamController<Uint8List>? _frames;
  int _bytes = 0;
  int _voiced = 0;
  int _quiet = 0;
  bool _closed = false;
  String _prefix = '';
  String _latest = '';

  void add(Uint8List bytes) {
    if (_closed || bytes.isEmpty) return;
    if (_frames == null || _bytes + bytes.length > 28 * 32000) {
      _closeSegment();
      _prefix = _latest;
      _bytes = 0;
      final frames = _frames = StreamController<Uint8List>();
      unawaited(_preview(_socket = _create(), frames.stream));
    }
    _bytes += bytes.length;
    _frames!.add(bytes);
    final pcm = ByteData.sublistView(bytes);
    var energy = 0;
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      final sample = pcm.getInt16(i, Endian.little);
      energy += sample * sample;
    }
    if (energy * 2 > bytes.length * 400 * 400) {
      _voiced += bytes.length;
      _quiet = 0;
    } else {
      _quiet += bytes.length;
      if (_voiced >= 6400 && _quiet >= pause.inMilliseconds * 32) {
        close();
        _submit();
      }
    }
  }

  Future<void> _preview(
    WebsocketVoiceTransport socket,
    Stream<Uint8List> frames,
  ) async {
    socket.events.listen((event) {
      if (socket != _socket || event['type'] != 'partial') return;
      final text = event['text'];
      if (text is String && text.isNotEmpty) {
        _latest = '$_prefix $text'.trim();
        _caption(_latest);
      }
    });
    try {
      await socket.connect(context: const ConversationContext.freeChat());
      if (socket == _socket) await socket.uploadBufferedAudio(frames);
    } catch (_) {
      // Caption outages must not interrupt the local recording.
    } finally {
      await socket.close();
    }
  }

  void _closeSegment() {
    unawaited(_frames?.close());
    unawaited(_socket?.close());
    _socket = null;
  }

  void close() {
    _closed = true;
    _closeSegment();
  }
}
