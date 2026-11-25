import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';

/// Why a message could not be answered. Maps the `ai-chat` Edge Function's
/// error codes; see supabase/functions/README.md.
enum AiChatError {
  invalidInput,
  unauthorized,
  accountInactive,
  conversationNotFound,
  inProgress,
  conversationClosed,
  rateLimited,
  aiUnavailable,
  aiTimeout,
  network,
  unknown,
}

class AiChatException implements Exception {
  final AiChatError error;
  final int? retryAfterSeconds;

  const AiChatException(this.error, {this.retryAfterSeconds});

  @override
  String toString() => 'AiChatException($error)';
}

class AiChatReply {
  final String conversationId;
  final ChatMessage message;
  final bool handover;

  const AiChatReply({
    required this.conversationId,
    required this.message,
    required this.handover,
  });
}

/// HTTP status and decoded body of one `ai-chat` call.
typedef AiChatResponse = ({int status, Object? data});

typedef AiChatInvoker = Future<AiChatResponse> Function(Map<String, dynamic> body);

class AiChatService {
  static const functionName = 'ai-chat';
  static const maxMessageLength = 1000;

  /// Slightly longer than the Edge Function's own 45 s limit for n8n.
  static const requestTimeout = Duration(seconds: 55);

  final AiChatInvoker _invoke;
  final SupabaseClient? _client;

  AiChatService({AiChatInvoker? invoker, this._client})
    : _invoke = invoker ?? _invokeEdgeFunction;

  SupabaseClient get _db => _client ?? Supabase.instance.client;

  static Future<AiChatResponse> _invokeEdgeFunction(
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await Supabase.instance.client.functions.invoke(
        functionName,
        body: body,
      );
      return (status: response.status, data: response.data);
    } on FunctionException catch (error) {
      return (status: error.status, data: error.details);
    }
  }

  /// Random UUID v4 for `client_message_id`. Reuse it when retrying the same
  /// message so the server returns the stored reply instead of asking the AI
  /// twice.
  static String newClientMessageId([Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<AiChatReply> send({
    required String? conversationId,
    required String clientMessageId,
    required String text,
    required String language,
  }) async {
    final AiChatResponse response;
    try {
      response = await _invoke({
        'conversation_id': conversationId,
        'client_message_id': clientMessageId,
        'message': text,
        'language': language,
      }).timeout(requestTimeout);
    } on TimeoutException {
      throw const AiChatException(AiChatError.aiTimeout);
    } catch (error) {
      // Non-HTTP failures (no connection, DNS, TLS) surface here; HTTP
      // errors arrive as a status in the response.
      debugPrint('ai-chat request failed: $error');
      throw const AiChatException(AiChatError.network);
    }

    final data = response.data;
    if (response.status == 200 && data is Map) {
      final message = data['message'];
      final conversation = data['conversation_id'];
      if (message is Map && conversation is String) {
        return AiChatReply(
          conversationId: conversation,
          message: ChatMessage.fromRow(
            Map<String, dynamic>.from(message),
            action: ChatAction.fromJson(data['action']),
          ),
          handover: data['handover'] == true,
        );
      }
    }
    throw _errorFrom(response);
  }

  static AiChatException _errorFrom(AiChatResponse response) {
    final data = response.data;
    final code = data is Map ? data['error']?.toString() : null;
    final retryAfter = data is Map ? data['retry_after'] : null;
    debugPrint('ai-chat failed: ${response.status} $code');

    final error = switch (code) {
      'invalid_input' => AiChatError.invalidInput,
      'unauthorized' => AiChatError.unauthorized,
      'account_inactive' => AiChatError.accountInactive,
      'conversation_not_found' => AiChatError.conversationNotFound,
      'in_progress' => AiChatError.inProgress,
      'conversation_closed' => AiChatError.conversationClosed,
      'rate_limited' => AiChatError.rateLimited,
      'ai_timeout' => AiChatError.aiTimeout,
      'ai_unavailable' => AiChatError.aiUnavailable,
      _ => switch (response.status) {
        401 => AiChatError.unauthorized,
        429 => AiChatError.rateLimited,
        504 => AiChatError.aiTimeout,
        >= 500 => AiChatError.aiUnavailable,
        _ => AiChatError.unknown,
      },
    };
    return AiChatException(
      error,
      retryAfterSeconds: retryAfter is num ? retryAfter.ceil() : null,
    );
  }

  /// Most recently used conversation that can still take messages.
  Future<String?> latestConversationId() async {
    final row = await _db
        .from('chat_conversations')
        .select('id')
        .neq('status', 'closed')
        .order('last_message_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row?['id']?.toString();
  }

  /// Oldest-first history of a conversation (RLS limits it to the owner).
  Future<List<ChatMessage>> loadHistory(
    String conversationId, {
    int limit = 50,
  }) async {
    final rows = await _db
        .from('chat_messages')
        .select('id, role, content, created_at, metadata, client_message_id')
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.reversed.map(ChatMessage.fromRow).toList();
  }
}
