import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/utils/chat_markup.dart';

const _b = ChatInlineStyle.bold;
const _i = ChatInlineStyle.italic;
const _s = ChatInlineStyle.strike;
const _c = ChatInlineStyle.code;

ChatSegment _seg(String text, [Set<ChatInlineStyle> styles = const {}]) =>
    ChatSegment(text, styles);

void main() {
  group('parseChatInline', () {
    test('bold, italic, strike and code', () {
      expect(parseChatInline('Harga *Rp660.000* per paket'), [
        _seg('Harga '),
        _seg('Rp660.000', {_b}),
        _seg(' per paket'),
      ]);
      expect(parseChatInline('_low back pain_'), [
        _seg('low back pain', {_i}),
      ]);
      expect(parseChatInline('~Rp250.000~ *Rp200.000*'), [
        _seg('Rp250.000', {_s}),
        _seg(' '),
        _seg('Rp200.000', {_b}),
      ]);
      expect(parseChatInline('Kode `HEMAT10` dan ```PROMO```'), [
        _seg('Kode '),
        _seg('HEMAT10', {_c}),
        _seg(' dan '),
        _seg('PROMO', {_c}),
      ]);
    });

    test('nested styles combine', () {
      expect(parseChatInline('*_penting_* ya'), [
        _seg('penting', {_b, _i}),
        _seg(' ya'),
      ]);
      expect(parseChatInline('*harga ~lama~ baru*'), [
        _seg('harga ', {_b}),
        _seg('lama', {_b, _s}),
        _seg(' baru', {_b}),
      ]);
    });

    test('closing marker may be followed by punctuation', () {
      expect(parseChatInline('Halo *Kak Budi*, jadwal (*Senin*).'), [
        _seg('Halo '),
        _seg('Kak Budi', {_b}),
        _seg(', jadwal ('),
        _seg('Senin', {_b}),
        _seg(').'),
      ]);
    });

    test('text that only looks like markup stays as typed', () {
      for (final text in [
        '5 * 3 * 2',
        'nama_file_baru.pdf',
        '~30 menit sampai ~45 menit',
        '*syarat berlaku',
        'Rp660.000',
        'a*b*c',
        '* bukan tebal *',
        '**',
        '~',
        '`',
        '``',
        'tanda ` saja',
        'buka ```',
        '',
      ]) {
        expect(
          parseChatInline(text),
          text.isEmpty ? isEmpty : [_seg(text)],
          reason: text,
        );
      }
    });

    test('markdown double markers are read as single ones', () {
      expect(parseChatInline('**Harga** dan ~~lama~~'), [
        _seg('Harga', {_b}),
        _seg(' dan '),
        _seg('lama', {_s}),
      ]);
      // Inside a word they are left alone.
      expect(parseChatInline('x__init__y'), [_seg('x__init__y')]);
    });

    test('three styles can wrap the same text', () {
      expect(parseChatInline('*_~semua~_*'), [
        _seg('semua', {_b, _i, _s}),
      ]);
    });
  });

  group('parseChatMarkup', () {
    test('paragraph keeps its line breaks', () {
      final blocks = parseChatMarkup('Baris satu\nBaris *dua*');
      expect(blocks, hasLength(1));
      expect(blocks.single.type, ChatBlockType.paragraph);
      expect(blocks.single.segments, [
        _seg('Baris satu\nBaris '),
        _seg('dua', {_b}),
      ]);
    });

    test('a marker does not span two lines', () {
      final blocks = parseChatMarkup('*awal\nakhir*');
      expect(blocks.single.plainText, '*awal\nakhir*');
      expect(blocks.single.segments.every((s) => s.styles.isEmpty), isTrue);
    });

    test('blank lines split paragraphs and are remembered', () {
      final blocks = parseChatMarkup('Halo Kak.\n\n\nSilakan pilih.');
      expect(blocks.map((b) => b.plainText), ['Halo Kak.', 'Silakan pilih.']);
      expect(blocks.map((b) => b.afterBlankLine), [false, true]);
    });

    test('bullets, numbers and quotes', () {
      final blocks = parseChatMarkup(
        'Cabang:\n- *Malang*\n* Surabaya\n• Sidoarjo\n1. Pilih kota\n2) Bayar\n> Catatan',
      );
      expect(blocks.map((b) => b.type), [
        ChatBlockType.paragraph,
        ChatBlockType.bullet,
        ChatBlockType.bullet,
        ChatBlockType.bullet,
        ChatBlockType.numbered,
        ChatBlockType.numbered,
        ChatBlockType.quote,
      ]);
      expect(blocks[1].segments, [
        _seg('Malang', {_b}),
      ]);
      expect(blocks[2].plainText, 'Surabaya');
      expect(blocks[4].marker, '1.');
      expect(blocks[5].marker, '2.');
      expect(blocks[5].plainText, 'Bayar');
      expect(blocks[6].plainText, 'Catatan');
    });

    test('lines that only start like a list stay paragraphs', () {
      final blocks = parseChatMarkup(
        '*Senin* buka\n10.00 WIB\n-5 derajat\n>=3 sesi',
      );
      expect(blocks.single.type, ChatBlockType.paragraph);
      expect(
        blocks.single.plainText,
        'Senin buka\n10.00 WIB\n-5 derajat\n>=3 sesi',
      );
    });

    test('fenced code block keeps its text as written', () {
      final blocks = parseChatMarkup(
        'Contoh:\n```\nKODE *A*\nBARIS 2\n```\nSelesai',
      );
      expect(blocks.map((b) => b.type), [
        ChatBlockType.paragraph,
        ChatBlockType.code,
        ChatBlockType.paragraph,
      ]);
      expect(blocks[1].plainText, 'KODE *A*\nBARIS 2');
    });

    test('unclosed fence is plain text', () {
      final blocks = parseChatMarkup('```\nbelum ditutup');
      expect(blocks.single.type, ChatBlockType.paragraph);
      expect(blocks.single.plainText, '```\nbelum ditutup');
    });

    test('empty and whitespace-only input give no blocks', () {
      expect(parseChatMarkup(''), isEmpty);
      expect(parseChatMarkup(' \n\n '), isEmpty);
    });

    test('long input is parsed', () {
      final text = List.filled(400, '*a* b_c ~d').join(' ');
      final blocks = parseChatMarkup(text);
      expect(blocks.single.plainText, contains('a b_c ~d'));
    });
  });
}
