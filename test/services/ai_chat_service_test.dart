import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/models/chat_message.dart';
import 'package:kedotaapp/services/ai_chat_service.dart';

const _conversationId = '3f1d2c4b-8a9e-4f10-9b2a-1c2d3e4f5a6b';
const _clientId = '0b6f1e2a-7c3d-4e5f-8a9b-0c1d2e3f4a5b';

AiChatService _serviceReturning(
  AiChatResponse response, {
  List<Map<String, dynamic>>? requests,
}) => AiChatService(
  invoker: (body) async {
    requests?.add(body);
    return response;
  },
);

Future<AiChatReply> _send(AiChatService service) => service.send(
  conversationId: null,
  clientMessageId: _clientId,
  text: 'Berapa harga 3x sesi?',
  language: 'id',
);

Matcher _throwsChatError(AiChatError error, {int? retryAfter}) => throwsA(
  isA<AiChatException>()
      .having((e) => e.error, 'error', error)
      .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', retryAfter),
);

void main() {
  group('AiChatService.send', () {
    test('maps a successful reply and sends the expected body', () async {
      final requests = <Map<String, dynamic>>[];
      final service = _serviceReturning((
        status: 200,
        data: {
          'conversation_id': _conversationId,
          'message': {
            'id': 42,
            'role': 'assistant',
            'content': 'Paket 3x sesi Rp660.000.',
            'created_at': '2026-11-18T13:00:00.000Z',
          },
          'handover': false,
          'action': {
            'type': 'open_booking',
            'prefill': {'service_type': 'Klinik', 'city': 'Malang'},
          },
        },
      ), requests: requests);

      final reply = await _send(service);

      expect(requests.single, {
        'conversation_id': null,
        'client_message_id': _clientId,
        'message': 'Berapa harga 3x sesi?',
        'language': 'id',
      });
      expect(reply.conversationId, _conversationId);
      expect(reply.handover, isFalse);
      expect(reply.message.id, 42);
      expect(reply.message.role, ChatRole.assistant);
      expect(reply.message.content, 'Paket 3x sesi Rp660.000.');
      expect(reply.message.action.isBooking, isTrue);
      expect(reply.message.action.serviceType, 'Klinik');
      expect(reply.message.action.city, 'Malang');
    });

    test('maps 429 to rateLimited with retry_after', () {
      final service = _serviceReturning((
        status: 429,
        data: {'error': 'rate_limited', 'retry_after': 37},
      ));
      expect(
        _send(service),
        _throwsChatError(AiChatError.rateLimited, retryAfter: 37),
      );
    });

    test('maps known error codes', () {
      const cases = {
        'ai_unavailable': AiChatError.aiUnavailable,
        'ai_timeout': AiChatError.aiTimeout,
        'in_progress': AiChatError.inProgress,
        'conversation_not_found': AiChatError.conversationNotFound,
        'account_inactive': AiChatError.accountInactive,
        'unauthorized': AiChatError.unauthorized,
      };
      for (final entry in cases.entries) {
        final service = _serviceReturning((
          status: 400,
          data: {'error': entry.key},
        ));
        expect(_send(service), _throwsChatError(entry.value));
      }
    });

    test('falls back to the HTTP status when the body has no code', () {
      expect(
        _send(_serviceReturning((status: 500, data: 'oops'))),
        _throwsChatError(AiChatError.aiUnavailable),
      );
      expect(
        _send(_serviceReturning((status: 504, data: null))),
        _throwsChatError(AiChatError.aiTimeout),
      );
      expect(
        _send(_serviceReturning((status: 401, data: null))),
        _throwsChatError(AiChatError.unauthorized),
      );
    });

    test('treats a malformed 200 body as unknown', () {
      expect(
        _send(_serviceReturning((status: 200, data: {'reply': 'x'}))),
        _throwsChatError(AiChatError.unknown),
      );
    });

    test('maps a timeout and transport failures', () {
      final timingOut = AiChatService(
        invoker: (_) => Future.error(TimeoutException('slow')),
      );
      final offline = AiChatService(
        invoker: (_) => Future.error(Exception('Failed host lookup')),
      );
      expect(_send(timingOut), _throwsChatError(AiChatError.aiTimeout));
      expect(_send(offline), _throwsChatError(AiChatError.network));
    });
  });

  test('newClientMessageId returns distinct UUID v4 values', () {
    final uuidV4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    final random = Random(7);
    final ids = List.generate(
      50,
      (_) => AiChatService.newClientMessageId(random),
    );
    expect(ids.every(uuidV4.hasMatch), isTrue);
    expect(ids.toSet(), hasLength(50));
  });

  group('ChatAction.fromJson', () {
    test('ignores unknown action types and missing prefill', () {
      expect(ChatAction.fromJson({'type': 'delete_everything'}).type, 'none');
      expect(ChatAction.fromJson(null).type, 'none');
      final whatsapp = ChatAction.fromJson({'type': 'open_whatsapp_cs'});
      expect(whatsapp.isWhatsApp, isTrue);
      expect(whatsapp.city, isNull);
    });

    test('drops blank prefill fields', () {
      final action = ChatAction.fromJson({
        'type': 'open_booking',
        'prefill': {'service_type': ' ', 'city': 'Surabaya', 'complaint': 3},
      });
      expect(action.serviceType, isNull);
      expect(action.city, 'Surabaya');
      expect(action.complaint, isNull);
    });
  });
}
