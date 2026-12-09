import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../models/vocab_models.dart';
import '../providers/vocabulary_providers.dart';
import 'word_definition_rows.dart';
import 'word_pronunciation_button.dart';

/// Keeps normal paragraph wrapping and opens a card at the actual glyphs.
class WordLookupText extends StatefulWidget {
  const WordLookupText(
    this.text, {
    required this.source,
    this.style,
    super.key,
  });

  final String text;
  final String source;
  final TextStyle? style;

  @override
  State<WordLookupText> createState() => _WordLookupTextState();
}

class _WordLookupTextState extends State<WordLookupText> {
  static final _words = RegExp(r"[A-Za-z]+(?:['’‘\-‑][A-Za-z]+)*");
  final _paragraphKey = GlobalKey();
  TextSelection? _selected;

  void _lookup(LongPressStartDetails details) {
    if (_selected != null) return;
    final paragraph = _paragraphKey.currentContext?.findRenderObject();
    if (paragraph is! RenderParagraph) return;
    final local = paragraph.globalToLocal(details.globalPosition);
    final offset = paragraph.getPositionForOffset(local).offset;
    for (final match in _words.allMatches(widget.text)) {
      if (offset < match.start || offset > match.end) continue;
      final selection = TextSelection(
        baseOffset: match.start,
        extentOffset: match.end,
      );
      final boxes = paragraph.getBoxesForSelection(selection);
      for (final box in boxes) {
        final rect = box.toRect();
        if (!rect.inflate(1).contains(local)) continue;
        _showLookup(paragraph, rect, selection);
        return;
      }
    }
  }

  Future<void> _showLookup(
    RenderParagraph paragraph,
    Rect rect,
    TextSelection selection,
  ) async {
    final overlay =
        Navigator.of(
              context,
              rootNavigator: true,
            ).overlay!.context.findRenderObject()!
            as RenderBox;
    final sentence = widget.text;
    final source = widget.source;
    Rect anchor() => Rect.fromPoints(
      overlay.globalToLocal(paragraph.localToGlobal(rect.topLeft)),
      overlay.globalToLocal(paragraph.localToGlobal(rect.bottomRight)),
    );
    setState(() => _selected = selection);
    try {
      if (anchor().top < MediaQuery.paddingOf(context).top + 210) {
        await Scrollable.ensureVisible(context, alignment: .5);
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted || !paragraph.attached || !overlay.attached) return;
      final position = anchor();
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: '关闭查词',
        barrierColor: Colors.transparent,
        requestFocus: false,
        transitionDuration: const Duration(milliseconds: 120),
        pageBuilder: (context, _, _) => _AnchoredLookup(
          anchor: position,
          word: selection.textInside(sentence),
          sentence: sentence,
          source: source,
        ),
      );
    } finally {
      if (mounted) setState(() => _selected = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final selected = _selected;
    final text = widget.text;
    return GestureDetector(
      onLongPressStart: _lookup,
      child: Text.rich(
        selected == null || selected.end > text.length
            ? TextSpan(text: text)
            : TextSpan(
                children: [
                  TextSpan(text: selected.textBefore(text)),
                  TextSpan(
                    text: selected.textInside(text),
                    style: const TextStyle(backgroundColor: Color(0x663B6EF6)),
                  ),
                  TextSpan(text: selected.textAfter(text)),
                ],
              ),
        key: _paragraphKey,
        style: style,
      ),
    );
  }
}

class _AnchoredLookup extends ConsumerStatefulWidget {
  const _AnchoredLookup({
    required this.anchor,
    required this.word,
    required this.sentence,
    required this.source,
  });

  final Rect anchor;
  final String word;
  final String sentence;
  final String source;

  @override
  ConsumerState<_AnchoredLookup> createState() => _AnchoredLookupState();
}

class _AnchoredLookupState extends ConsumerState<_AnchoredLookup> {
  late Future<(WordLookupResult?, bool)> _entry = _load();
  bool _saving = false;
  bool _saved = false;

  Future<(WordLookupResult?, bool)> _load() async {
    final repository = ref.read(vocabularyRepositoryProvider);
    final result = await ref
        .read(offlineWordDictionaryProvider)
        .lookup(widget.word);
    return (result, result != null && await repository.isSaved(result.word));
  }

  Future<void> _save(WordLookupResult word) async {
    setState(() => _saving = true);
    try {
      await saveVocabWord(
        ref,
        word: word.word,
        meaningZh: word.meaningZh,
        senses: word.senses.take(2).toList(growable: false),
        phonetic: word.phonetic,
        exampleEn: widget.sentence,
        source: widget.source,
      );
      if (mounted) setState(() => _saved = true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，请重试。')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final padding = MediaQuery.paddingOf(context);
      final bottomInset = math.max(
        padding.bottom,
        MediaQuery.viewInsetsOf(context).bottom,
      );
      const margin = 12.0;
      const tip = 9.0;
      final width = math.min(260.0, constraints.maxWidth - margin * 2);
      final left = (widget.anchor.center.dx - width / 2)
          .clamp(margin, constraints.maxWidth - margin - width)
          .toDouble();
      final aboveRoom = widget.anchor.top - padding.top - margin;
      final belowRoom =
          constraints.maxHeight - bottomInset - margin - widget.anchor.bottom;
      final above = aboveRoom >= 160 || aboveRoom >= belowRoom;
      final maximumHeight = math.max(
        0.0,
        math.min(260.0, (above ? aboveRoom : belowRoom) - tip),
      );
      final pointerX = (widget.anchor.center.dx - left - tip)
          .clamp(10.0, width - 28)
          .toDouble();
      final pointer = Padding(
        padding: EdgeInsets.only(left: pointerX),
        child: Transform.flip(
          flipY: !above,
          child: const CustomPaint(
            size: Size(tip * 2, tip),
            painter: _LookupPointer(),
          ),
        ),
      );
      return Stack(
        children: [
          Positioned(
            left: left,
            width: width,
            bottom: above ? constraints.maxHeight - widget.anchor.top : null,
            top: above ? null : widget.anchor.bottom,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!above) pointer,
                Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  elevation: 8,
                  shadowColor: const Color(0x432A3550),
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maximumHeight),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 12, 5),
                      child: FutureBuilder<(WordLookupResult?, bool)>(
                        future: _entry,
                        builder: _buildEntry,
                      ),
                    ),
                  ),
                ),
                if (above) pointer,
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _buildEntry(
    BuildContext context,
    AsyncSnapshot<(WordLookupResult?, bool)> state,
  ) {
    final result = state.data?.$1;
    final saved = _saved || state.data?.$2 == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                widget.word,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            WordPronunciationButton(word: widget.word),
          ],
        ),
        if (state.connectionState != ConnectionState.done)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: LinearProgressIndicator(),
          )
        else if (state.hasError)
          TextButton(
            onPressed: () => setState(() => _entry = _load()),
            child: const Text('查词失败，点击重试'),
          )
        else if (result == null)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('本地词典暂未收录'),
          )
        else ...[
          WordDefinitionRows(senses: result.senses.take(2), maxLines: 3),
          const Divider(height: 10, color: AppColors.outline),
          TextButton.icon(
            onPressed: saved || _saving ? null : () => _save(result),
            icon: Icon(
              saved ? Icons.check_rounded : Icons.add_rounded,
              size: 18,
            ),
            label: Text(saved ? '已加入生词本' : '加入生词本'),
          ),
        ],
      ],
    );
  }
}

class _LookupPointer extends CustomPainter {
  const _LookupPointer();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.surface);
  }

  @override
  bool shouldRepaint(_LookupPointer oldDelegate) => false;
}
