import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/models/chat_message.dart';
import 'package:kedotaapp/screens/home/ai_chat_screen.dart';
import 'package:kedotaapp/screens/home/support_info_screens.dart';
import 'package:kedotaapp/services/ai_chat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _conversationId = '3f1d2c4b-8a9e-4f10-9b2a-1c2d3e4f5a6b';

class _SentMessage {
  final String? conversationId;
  final String clientMessageId;
  final String text;
  const _SentMessage(this.conversationId, this.clientMessageId, this.text);
}

/// Replays queued outcomes: an [AiChatReply], an [AiChatException], or a
/// [Completer] that the test completes later.
class _FakeAiChatService extends AiChatService {
  final List<Object> outcomes;
  final List<ChatMessage> history;
  final sent = <_SentMessage>[];

  _FakeAiChatService(this.outcomes, {this.history = const []});

  @override
  Future<String?> latestConversationId() async =>
      history.isEmpty ? null : _conversationId;

  @override
  Future<List<ChatMessage>> loadHistory(
    String conversationId, {
    int limit = 50,
  }) async => history;

  @override
  Future<AiChatReply> send({
    required String? conversationId,
    required String clientMessageId,
    required String text,
    required String language,
  }) async {
    sent.add(_SentMessage(conversationId, clientMessageId, text));
    final outcome = outcomes.removeAt(0);
    if (outcome is AiChatException) throw outcome;
    if (outcome is Completer<AiChatReply>) return outcome.future;
    return outcome as AiChatReply;
  }
}

AiChatReply _reply(String content, {ChatAction action = ChatAction.none}) =>
    AiChatReply(
      conversationId: _conversationId,
      handover: action.isWhatsApp,
      message: ChatMessage(
        id: content.hashCode,
        localId: 'server-${content.hashCode}',
        role: ChatRole.assistant,
        content: content,
        createdAt: DateTime(2026, 11, 18, 20),
        action: action,
      ),
    );

Future<void> _pumpScreen(WidgetTester tester, AiChatService service) async {
  await tester.pumpWidget(
    MaterialApp(home: AiChatScreen(service: service, skipConsent: true)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('suggestion sends a message and shows the booking action', (
    tester,
  ) async {
    final pending = Completer<AiChatReply>();
    final service = _FakeAiChatService([pending]);
    await _pumpScreen(tester, service);

    expect(find.text('Halo! Ada yang bisa dibantu?'), findsOneWidget);
    await tester.tap(find.text('Berapa harga paket terapi?'));
    await tester.pump();

    expect(service.sent.single.text, 'Berapa harga paket terapi?');
    expect(service.sent.single.conversationId, isNull);
    expect(find.bySemanticsLabel('Asisten sedang mengetik'), findsOneWidget);

    pending.complete(
      _reply(
        'Paket 3x sesi di Klinik Malang Rp660.000.',
        action: const ChatAction(
          type: ChatAction.typeBooking,
          serviceType: 'Klinik',
          city: 'Malang',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Paket 3x sesi di Klinik Malang Rp660.000.'), findsOneWidget);
    expect(find.text('Buat Reservasi'), findsOneWidget);
    expect(find.bySemanticsLabel('Asisten sedang mengetik'), findsNothing);
  });

  testWidgets('failed message retries with the same client id', (
    tester,
  ) async {
    final service = _FakeAiChatService([
      const AiChatException(AiChatError.aiUnavailable),
      _reply('Cabang Kedota ada di 5 kota.'),
    ]);
    await _pumpScreen(tester, service);

    await tester.enterText(find.byType(TextField), 'Cabang di mana saja?');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(find.textContaining('Asisten sedang tidak tersedia'), findsOneWidget);
    expect(find.textContaining('Ketuk untuk coba lagi.'), findsOneWidget);

    await tester.tap(find.textContaining('Ketuk untuk coba lagi.'));
    await tester.pumpAndSettle();

    expect(service.sent, hasLength(2));
    expect(service.sent[1].clientMessageId, service.sent[0].clientMessageId);
    expect(find.text('Cabang Kedota ada di 5 kota.'), findsOneWidget);
    expect(find.textContaining('Ketuk untuk coba lagi.'), findsNothing);
  });

  testWidgets('handover reply offers WhatsApp CS and reuses the conversation', (
    tester,
  ) async {
    final service = _FakeAiChatService([
      _reply('Silakan lanjut ke CS.', action: const ChatAction(type: ChatAction.typeWhatsApp)),
      _reply('Baik.'),
    ]);
    await _pumpScreen(tester, service);

    await tester.enterText(find.byType(TextField), 'Mau bicara dengan admin');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Chat CS via WhatsApp'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Terima kasih');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(service.sent[1].conversationId, _conversationId);
  });

  testWidgets('loads the latest conversation history', (tester) async {
    final service = _FakeAiChatService(
      [],
      history: [
        ChatMessage(
          id: 1,
          localId: 'a',
          role: ChatRole.user,
          content: 'Jadwal saya kapan?',
          createdAt: DateTime(2026, 11, 18, 19),
        ),
        ChatMessage(
          id: 2,
          localId: 'server-2',
          role: ChatRole.assistant,
          content: 'Jumat, 20 November pukul 10.00 WIB.',
          createdAt: DateTime(2026, 11, 18, 19, 1),
        ),
      ],
    );
    await _pumpScreen(tester, service);

    expect(find.text('Jadwal saya kapan?'), findsOneWidget);
    expect(find.text('Jumat, 20 November pukul 10.00 WIB.'), findsOneWidget);
    expect(find.text('Halo! Ada yang bisa dibantu?'), findsNothing);
  });

  testWidgets('formats AI replies but shows patient text as typed', (
    tester,
  ) async {
    final service = _FakeAiChatService(
      [],
      history: [
        ChatMessage(
          id: 1,
          localId: 'a',
          role: ChatRole.user,
          content: 'Apa arti *tebal*?',
          createdAt: DateTime(2026, 12, 8, 9),
        ),
        ChatMessage(
          id: 2,
          localId: 'server-2',
          role: ChatRole.assistant,
          content:
              'Paket 3x sesi *Rp660.000*, harga lama ~Rp750.000~.\n'
              'Cabang Home Care:\n- _Surabaya_\n- Sidoarjo',
          createdAt: DateTime(2026, 12, 8, 9, 1),
        ),
      ],
    );
    await _pumpScreen(tester, service);

    // The patient's own message keeps its asterisks.
    expect(find.text('Apa arti *tebal*?'), findsOneWidget);

    // The reply shows no markers, and each marked run has its style.
    final paragraph = find.text(
      'Paket 3x sesi Rp660.000, harga lama Rp750.000.\nCabang Home Care:',
    );
    expect(paragraph, findsOneWidget);
    final spans = (tester.widget<Text>(paragraph).textSpan! as TextSpan)
        .children!
        .cast<TextSpan>();
    TextStyle? styleOf(String text) =>
        spans.firstWhere((span) => span.text == text).style;
    expect(styleOf('Rp660.000')?.fontWeight, FontWeight.w700);
    expect(
      styleOf('Rp750.000')?.decoration,
      TextDecoration.lineThrough,
    );

    // List items render with a bullet instead of "- ".
    expect(find.text('•'), findsNWidgets(2));
    expect(find.text('Sidoarjo'), findsOneWidget);
    final surabaya = (tester.widget<Text>(find.text('Surabaya')).textSpan!
            as TextSpan)
        .children!
        .single;
    expect(surabaya.style?.fontStyle, FontStyle.italic);
    expect(find.textContaining('*'), findsOneWidget);
  });

  testWidgets('SupportScreen matches Figma layout and opens Virtual Assistant chat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: SupportScreen(
          chatService: _FakeAiChatService(const []),
          skipChatConsent: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dukungan Pelanggan'), findsOneWidget);
    expect(find.text('Ada pertanyaan atau pengaduan?'), findsOneWidget);
    expect(find.text('Pertanyaan layanan'), findsOneWidget);
    expect(find.text('Permintaan akses data'), findsOneWidget);
    expect(find.text('Jam Operasional'), findsOneWidget);
    expect(find.text('08:00 - 20:00'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('0816-4546-0939'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Kontak'), findsOneWidget);
    expect(find.text('0816-4546-0939'), findsOneWidget);
    expect(find.text('Memiliki pertanyaan lain?'), findsOneWidget);
    expect(find.text('Mulai Chat'), findsOneWidget);

    await tester.tap(find.text('Mulai Chat'));
    await tester.pumpAndSettle();

    expect(find.byType(AiChatScreen), findsOneWidget);
    if (find.text('Saya Mengerti').evaluate().isNotEmpty) {
      await tester.tap(find.text('Saya Mengerti'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Kedota Care'), findsOneWidget);
    expect(find.text('Asisten Virtual'), findsOneWidget);
    expect(find.text('Ketik Pesan'), findsOneWidget);
  });

  group('bookingTargetFor', () {
    String homeCare(String city) => 'Home Care $city';

    test('maps clinic, home care, and unknown prefills', () {
      expect(
        bookingTargetFor(
          const ChatAction(type: ChatAction.typeBooking, serviceType: 'Klinik'),
          homeCare,
        ),
        ('Klinik', 'Klinik Kedota Malang'),
      );
      expect(
        bookingTargetFor(
          const ChatAction(
            type: ChatAction.typeBooking,
            serviceType: 'Home Care',
            city: 'Malang',
          ),
          homeCare,
        ),
        ('Home Care', 'Home Care Malang'),
      );
      expect(
        bookingTargetFor(
          const ChatAction(
            type: ChatAction.typeBooking,
            serviceType: 'Klinik',
            city: 'Surabaya',
          ),
          homeCare,
        ),
        ('Home Care', 'Home Care Surabaya'),
      );
      expect(
        bookingTargetFor(
          const ChatAction(type: ChatAction.typeBooking, city: 'Malang'),
          homeCare,
        ),
        (null, null),
      );
      expect(
        bookingTargetFor(
          const ChatAction(type: ChatAction.typeBooking, serviceType: 'Home Care'),
          homeCare,
        ),
        (null, null),
      );
    });
  });
}
