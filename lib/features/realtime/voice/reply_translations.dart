import 'package:flutter/foundation.dart';

import 'voice_conversation_controller.dart';

/// Text and button state shown under one AI reply.
class ReplyTranslation {
  const ReplyTranslation.hidden() : text = '', tooltip = '翻译';
  const ReplyTranslation.expanded(String value)
    : text = value == '' ? '翻译中…' : value,
      tooltip = '收起翻译';
  const ReplyTranslation.failed() : text = '翻译失败，请再点一次翻译按钮。', tooltip = '重试翻译';

  final String text;
  final String tooltip;
}

class _Entry {
  bool expanded = false;
  bool pending = false;
  String translation = '';
}

/// Page-scoped so local greetings survive list recycling without being added
/// to the conversation history. A level change may reuse an ID with new text.
class ReplyTranslations {
  ReplyTranslations({required this.translate, required this.onChanged});

  final Future<String> Function(String) translate;
  final VoidCallback onChanged;
  final _entries = <(String, String), _Entry>{};

  ReplyTranslation forMessage(VoiceMessage message) {
    final entry = _entries[(message.id, message.text)];
    if (entry == null || !entry.expanded) {
      return const ReplyTranslation.hidden();
    }
    final text = message.translation.isEmpty
        ? entry.translation
        : message.translation;
    if (text.isEmpty && !entry.pending) return const ReplyTranslation.failed();
    return ReplyTranslation.expanded(text);
  }

  Future<void> toggle(
    VoiceMessage message,
    VoiceConversationController controller,
  ) async {
    if (message.child || message.text.trim().isEmpty) return;
    final key = (message.id, message.text);
    final entry = _entries.putIfAbsent(key, _Entry.new);
    if (entry.pending ||
        entry.translation.isNotEmpty ||
        message.translation.isNotEmpty) {
      entry.expanded = !entry.expanded;
      onChanged();
      return;
    }

    entry.expanded = true;
    entry.pending = true;
    onChanged();
    try {
      final result = await translate(message.text);
      if (!identical(_entries[key], entry)) return;
      entry.translation = result;
      controller.storeReplyTranslation(
        message.id,
        result,
        sourceText: message.text,
      );
    } on Exception {
      // An expanded entry without a result offers a single-tap retry.
    } finally {
      if (identical(_entries[key], entry)) {
        entry.pending = false;
        onChanged();
      }
    }
  }

  /// Invalidate outstanding callbacks on session switch or page disposal.
  void clear() => _entries.clear();
}
