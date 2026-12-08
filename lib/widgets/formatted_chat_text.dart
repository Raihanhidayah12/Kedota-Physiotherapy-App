import 'package:flutter/material.dart';

import '../utils/chat_markup.dart';

/// Renders an AI chat reply written in WhatsApp-style markup (see
/// [parseChatMarkup]) as styled, selectable text without the raw markers.
class FormattedChatText extends StatelessWidget {
  final String text;
  final TextStyle style;

  /// Bullet and number labels, and the quote bar.
  final Color accentColor;

  /// Struck-through text and quotes.
  final Color mutedColor;

  /// Background of monospace text.
  final Color codeBackground;

  const FormattedChatText(
    this.text, {
    super.key,
    required this.style,
    required this.accentColor,
    required this.mutedColor,
    this.codeBackground = const Color(0xFFEAF4F3),
  });

  // Bubbles rebuild on every list update; parse each reply only once.
  // Map literals keep insertion order, so the first key is the oldest.
  static final _cache = <String, List<ChatBlock>>{};
  static const _cacheSize = 64;

  static List<ChatBlock> _blocksFor(String text) {
    final cached = _cache.remove(text);
    if (cached != null) return _cache[text] = cached;
    final blocks = parseChatMarkup(text);
    _cache[text] = blocks;
    if (_cache.length > _cacheSize) _cache.remove(_cache.keys.first);
    return blocks;
  }

  @override
  Widget build(BuildContext context) {
    final blocks = _blocksFor(text);
    if (blocks.isEmpty) return SelectableText(text, style: style);

    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      if (i > 0) {
        children.add(SizedBox(height: _gapBetween(blocks[i - 1], blocks[i])));
      }
      children.add(_block(blocks[i]));
    }
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  double _gapBetween(ChatBlock previous, ChatBlock next) {
    if (next.afterBlankLine) return 10;
    if (_isListItem(previous) && _isListItem(next)) return 3;
    return 4;
  }

  static bool _isListItem(ChatBlock block) =>
      block.type == ChatBlockType.bullet ||
      block.type == ChatBlockType.numbered;

  Widget _block(ChatBlock block) {
    switch (block.type) {
      case ChatBlockType.paragraph:
        return Text.rich(_spans(block.segments, style));
      case ChatBlockType.bullet:
      case ChatBlockType.numbered:
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 16),
              child: Text(
                block.marker ?? '•',
                style: style.copyWith(
                  color: accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Flexible(child: Text.rich(_spans(block.segments, style))),
          ],
        );
      case ChatBlockType.quote:
        final quoteStyle = style.copyWith(color: mutedColor);
        return Container(
          padding: const EdgeInsets.only(left: 9),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: accentColor.withValues(alpha: 0.55),
                width: 3,
              ),
            ),
          ),
          child: Text.rich(_spans(block.segments, quoteStyle)),
        );
      case ChatBlockType.code:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: codeBackground,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(block.plainText, style: style.merge(_monospace(style))),
        );
    }
  }

  TextSpan _spans(List<ChatSegment> segments, TextStyle base) => TextSpan(
    style: base,
    children: [
      for (final segment in segments)
        TextSpan(text: segment.text, style: _inlineStyle(segment.styles, base)),
    ],
  );

  TextStyle? _inlineStyle(Set<ChatInlineStyle> styles, TextStyle base) {
    if (styles.isEmpty) return null;
    var result = const TextStyle();
    if (styles.contains(ChatInlineStyle.code)) {
      result = _monospace(base).copyWith(backgroundColor: codeBackground);
    }
    if (styles.contains(ChatInlineStyle.bold)) {
      result = result.copyWith(fontWeight: FontWeight.w700);
    }
    if (styles.contains(ChatInlineStyle.italic)) {
      result = result.copyWith(fontStyle: FontStyle.italic);
    }
    if (styles.contains(ChatInlineStyle.strike)) {
      result = result.copyWith(
        color: mutedColor,
        decoration: TextDecoration.lineThrough,
        decorationColor: mutedColor,
      );
    }
    return result;
  }

  static TextStyle _monospace(TextStyle base) => TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: const ['Courier New', 'Courier'],
    fontSize: (base.fontSize ?? 14) * 0.93,
  );
}
