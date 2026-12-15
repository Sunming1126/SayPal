import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../data/tutoring_catalog.dart';

bool get hasNativeOralPractice =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

const _oralPracticeChannel = MethodChannel('saypal/oral_practice');

Future<void> prefetchLessonVideos(Iterable<String> videoIds) async {
  if (!hasNativeOralPractice) return;
  final ids = videoIds.where((id) => id.isNotEmpty).toSet().take(2).toList();
  if (ids.isEmpty) return;
  try {
    await _oralPracticeChannel.invokeMethod<void>('prefetchLessonVideos', {
      'videoIds': ids,
    });
  } on PlatformException {
    // Preloading is optional. Tapping a lesson still starts normal playback.
  } on MissingPluginException {
    // An older host can still open the lesson normally.
  }
}

Future<void> openTutoringLesson(TutoringLesson lesson) =>
    _oralPracticeChannel.invokeMethod<void>('openLesson', {
      'title': lesson.title,
      'videoId': lesson.videoId,
      'chapterId': lesson.chapterId,
      'unitId': lesson.unitId,
      'topicId': lesson.topicId,
      'difficulty': lesson.difficulty,
      'coverAsset': lesson.artwork,
    });

class OralPracticeEntryPage extends StatefulWidget {
  const OralPracticeEntryPage({super.key});

  @override
  State<OralPracticeEntryPage> createState() => _OralPracticeEntryPageState();
}

class _OralPracticeEntryPageState extends State<OralPracticeEntryPage> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_open());
    });
  }

  Future<void> _open() async {
    setState(() => _failed = false);
    try {
      await _oralPracticeChannel.invokeMethod<void>('open');
      if (!mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/scenario');
      }
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('视频电话陪练')),
    body: Center(
      child: _failed
          ? FilledButton(onPressed: _open, child: const Text('暂时无法打开，重试'))
          : const CircularProgressIndicator(),
    ),
  );
}
