import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../realtime/voice/buffered_pcm_recorder.dart';

// IELTS answers have their own per-turn limit, independent of the RTC buffer.
final ieltsRecorderFactoryProvider = Provider<PcmRecorder Function(Duration)>(
  (ref) =>
      (limit) => BufferedPcmRecorder(maxDuration: limit),
);

class IeltsSpeakingCapture {
  IeltsSpeakingCapture(
    this._recorder,
    void Function() onLimit, {
    required Future<void> Function() beforeStart,
  }) {
    final subscription = _recorder.frames.listen(_pcm.add);
    _drained = subscription.asFuture<void>();
    started = beforeStart().then((_) => _recorder.start(onLimit: onLimit));
  }

  final PcmRecorder _recorder;
  final _pcm = BytesBuilder(copy: false);
  late final Future<void> _drained;
  late final Future<void> started;

  Future<Uint8List> finish() async {
    // On release the page hands ownership to finish. Free the device before
    // the network request, even if the page is popped or startup fails.
    try {
      await started;
      await _recorder.stop();
      await _drained;
      return _pcm.takeBytes();
    } finally {
      await dispose();
    }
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
