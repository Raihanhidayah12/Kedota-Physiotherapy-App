/// Parser for the WhatsApp-style markup the in-app AI assistant writes:
/// `*bold*`, `_italic_`, `~strike~`, `` `code` ``, ```` ```code``` ````,
/// `- ` / `* ` bullets, `1. ` numbered items and `> ` quotes.
///
/// Markers follow WhatsApp's boundary rules, so ordinary text such as
/// `5 * 3`, `file_name` or `~30 menit` stays as typed. A marker without a
/// valid partner is shown literally. Links, images, headings and HTML are not
/// supported; they render as plain text.
library;

enum ChatInlineStyle { bold, italic, strike, code }

/// A run of text that shares one set of inline styles.
class ChatSegment {
  final String text;
  final Set<ChatInlineStyle> styles;

  const ChatSegment(this.text, [this.styles = const {}]);

  @override
  bool operator ==(Object other) =>
      other is ChatSegment &&
      other.text == text &&
      other.styles.length == styles.length &&
      other.styles.containsAll(styles);

  @override
  int get hashCode => Object.hash(text, Object.hashAllUnordered(styles));

  @override
  String toString() => 'ChatSegment(${text.replaceAll('\n', r'\n')}, $styles)';
}

enum ChatBlockType { paragraph, bullet, numbered, quote, code }

class ChatBlock {
  final ChatBlockType type;
  final List<ChatSegment> segments;

  /// The number label of a [ChatBlockType.numbered] item, such as `2.`.
  final String? marker;

  /// Whether a blank line came before this block in the source text.
  final bool afterBlankLine;

  const ChatBlock(
    this.type,
    this.segments, {
    this.marker,
    this.afterBlankLine = false,
  });

  String get plainText => segments.map((s) => s.text).join();

  @override
  String toString() => 'ChatBlock($type, ${marker ?? ''}$segments)';
}

/// Nested styles deeper than this are shown as plain text.
const _maxDepth = 3;

const _markerStyles = {
  '*': ChatInlineStyle.bold,
  '_': ChatInlineStyle.italic,
  '~': ChatInlineStyle.strike,
};

final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _space = RegExp(r'\s');
final _bulletLine = RegExp(r'^\s*[-*•]\s+(.*)$');
final _numberedLine = RegExp(r'^\s*(\d{1,3})[.)]\s+(.*)$');
final _quoteLine = RegExp(r'^\s*>\s+(.*)$');

// Markdown habits the model may still slip into: `**x**`, `__x__`, `~~x~~`.
final _doubleMarker = RegExp(
  r'(?<![\p{L}\p{N}])(\*\*|__|~~)(\S(?:.*?\S)?)\1(?![\p{L}\p{N}])',
  unicode: true,
);

bool _isWordChar(String char) => _wordChar.hasMatch(char);
bool _isSpace(String char) => _space.hasMatch(char);

/// Splits [source] into blocks with styled segments.
List<ChatBlock> parseChatMarkup(String source) {
  final lines = source.replaceAll('\r\n', '\n').split('\n');
  final blocks = <ChatBlock>[];
  final paragraph = <String>[];
  var blankBefore = false;
  var paragraphBlankBefore = false;

  void flushParagraph() {
    if (paragraph.isEmpty) return;
    final segments = <ChatSegment>[];
    for (var i = 0; i < paragraph.length; i++) {
      if (i > 0) segments.add(const ChatSegment('\n'));
      segments.addAll(parseChatInline(paragraph[i]));
    }
    blocks.add(
      ChatBlock(
        ChatBlockType.paragraph,
        _merge(segments),
        afterBlankLine: paragraphBlankBefore,
      ),
    );
    paragraph.clear();
  }

  void addBlock(
    ChatBlockType type,
    List<ChatSegment> segments, [
    String? marker,
  ]) {
    flushParagraph();
    blocks.add(
      ChatBlock(type, segments, marker: marker, afterBlankLine: blankBefore),
    );
    blankBefore = false;
  }

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];

    if (line.trim().isEmpty) {
      flushParagraph();
      if (blocks.isNotEmpty) blankBefore = true;
      continue;
    }

    final fenceEnd = _fencedBlockEnd(lines, i);
    if (fenceEnd != null) {
      final body = lines.sublist(i, fenceEnd + 1).join('\n').trim();
      final code = body
          .substring(3, body.length - 3)
          .replaceAll(RegExp(r'^\n+|\n+$'), '');
      if (code.trim().isNotEmpty) {
        addBlock(ChatBlockType.code, [
          ChatSegment(code, const {ChatInlineStyle.code}),
        ]);
      }
      i = fenceEnd;
      continue;
    }

    final bullet = _bulletLine.firstMatch(line);
    if (bullet != null) {
      addBlock(ChatBlockType.bullet, parseChatInline(bullet.group(1)!));
      continue;
    }
    final numbered = _numberedLine.firstMatch(line);
    if (numbered != null) {
      addBlock(
        ChatBlockType.numbered,
        parseChatInline(numbered.group(2)!),
        '${numbered.group(1)}.',
      );
      continue;
    }
    final quote = _quoteLine.firstMatch(line);
    if (quote != null) {
      addBlock(ChatBlockType.quote, parseChatInline(quote.group(1)!));
      continue;
    }

    if (paragraph.isEmpty) {
      paragraphBlankBefore = blankBefore;
      blankBefore = false;
    }
    paragraph.add(line.trimRight());
  }
  flushParagraph();
  return blocks;
}

/// Returns the index of the line that closes a ```` ``` ```` block opened on
/// [start], or null when [start] does not open one. A fence opened and
/// closed on the same line is inline code, handled by [parseChatInline].
int? _fencedBlockEnd(List<String> lines, int start) {
  final first = lines[start].trimLeft();
  if (!first.startsWith('```')) return null;
  if (first.substring(3).contains('```')) return null;
  for (var j = start + 1; j < lines.length; j++) {
    if (lines[j].trimRight().endsWith('```')) return j;
  }
  return null;
}

/// Parses the inline markers of one line.
List<ChatSegment> parseChatInline(String line) {
  final normalized = line.replaceAllMapped(
    _doubleMarker,
    (m) => '${m[1]![0]}${m[2]}${m[1]![0]}',
  );
  final out = <ChatSegment>[];
  _parseInline(normalized, const {}, 0, out);
  return _merge(out);
}

void _parseInline(
  String s,
  Set<ChatInlineStyle> styles,
  int depth,
  List<ChatSegment> out,
) {
  final buffer = StringBuffer();
  void flush() {
    if (buffer.isEmpty) return;
    out.add(ChatSegment(buffer.toString(), styles));
    buffer.clear();
  }

  var i = 0;
  while (i < s.length) {
    final char = s[i];

    if (char == '`') {
      final fence = s.startsWith('```', i) ? '```' : '`';
      // Search after at least one character of content.
      final from = i + fence.length + 1;
      final close = from < s.length ? s.indexOf(fence, from) : -1;
      if (close > 0) {
        flush();
        out.add(
          ChatSegment(s.substring(i + fence.length, close), {
            ...styles,
            ChatInlineStyle.code,
          }),
        );
        i = close + fence.length;
        continue;
      }
    }

    final style = _markerStyles[char];
    if (style != null && depth < _maxDepth && _canOpen(s, i)) {
      final close = _findClose(s, i);
      if (close != null) {
        flush();
        _parseInline(
          s.substring(i + 1, close),
          {...styles, style},
          depth + 1,
          out,
        );
        i = close + 1;
        continue;
      }
    }

    buffer.write(char);
    i++;
  }
  flush();
}

/// An opening marker starts the text or follows a non-word character other
/// than itself, and is followed by a non-space character.
bool _canOpen(String s, int i) {
  if (i + 1 >= s.length) return false;
  if (i > 0 && (_isWordChar(s[i - 1]) || s[i - 1] == s[i])) return false;
  return !_isSpace(s[i + 1]) && s[i + 1] != s[i];
}

/// The nearest closing marker that follows a non-space character and is
/// followed by the end of the text or a non-word character.
int? _findClose(String s, int open) {
  final marker = s[open];
  for (var j = open + 2; j < s.length; j++) {
    if (s[j] != marker) continue;
    if (_isSpace(s[j - 1])) continue;
    if (j + 1 < s.length && (_isWordChar(s[j + 1]) || s[j + 1] == marker)) {
      continue;
    }
    return j;
  }
  return null;
}

List<ChatSegment> _merge(List<ChatSegment> segments) {
  final merged = <ChatSegment>[];
  for (final segment in segments) {
    if (segment.text.isEmpty) continue;
    final last = merged.isEmpty ? null : merged.last;
    if (last != null &&
        last.styles.length == segment.styles.length &&
        last.styles.containsAll(segment.styles)) {
      merged[merged.length - 1] = ChatSegment(
        last.text + segment.text,
        last.styles,
      );
    } else {
      merged.add(segment);
    }
  }
  return merged;
}
