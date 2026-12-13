import 'dart:async';
import 'dart:typed_data';

import '../../realtime/voice/buffered_pcm_recorder.dart';

class IeltsSpeakingCapture {
  IeltsSpeakingCapture(
    Duration maxDuration,
    void Function() onLimit, {
    required Future<void> Function() beforeStart,
  }) : _recorder = BufferedPcmRecorder(maxDuration: maxDuration) {
    final subscription = _recorder.frames.listen(_pcm.add);
    _drained = subscription.asFuture<void>();
    started = beforeStart().then((_) => _recorder.start(onLimit: onLimit));
  }

  final PcmRecorder _recorder;
  final _pcm = BytesBuilder(copy: false);
  late final Future<void> _drained;
  late final Future<void> started;

  Future<Uint8List> finish() async {
    await started;
    await _recorder.stop();
    await _drained;
    return _pcm.takeBytes();
  }

  Future<void> dispose() async {
    try {
      await started;
    } on Exception {
      // Permission denial still needs recorder cleanup.
    }
    await _recorder.dispose();
  }
}
