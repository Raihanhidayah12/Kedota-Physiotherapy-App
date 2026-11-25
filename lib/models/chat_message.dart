enum ChatRole { user, assistant, cs }

enum ChatSendStatus { sending, sent, failed }

/// What the app should offer under an assistant reply.
class ChatAction {
  static const typeNone = 'none';
  static const typeBooking = 'open_booking';
  static const typeWhatsApp = 'open_whatsapp_cs';

  final String type;
  final String? serviceType;
  final String? city;
  final String? complaint;

  const ChatAction({
    this.type = typeNone,
    this.serviceType,
    this.city,
    this.complaint,
  });

  static const none = ChatAction();

  bool get isBooking => type == typeBooking;
  bool get isWhatsApp => type == typeWhatsApp;

  factory ChatAction.fromJson(Object? json) {
    if (json is! Map) return none;
    final type = json['type'];
    if (type != typeBooking && type != typeWhatsApp) return none;
    final prefill = json['prefill'];
    String? field(String key) {
      if (prefill is! Map) return null;
      final value = prefill[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    return ChatAction(
      type: type as String,
      serviceType: field('service_type'),
      city: field('city'),
      complaint: field('complaint'),
    );
  }
}

class ChatMessage {
  /// Server id; null until the message is stored.
  final int? id;

  /// Stable local key. For user messages this is the `client_message_id`
  /// sent to the server, so a retry is recognised as the same message.
  final String localId;
  final ChatRole role;
  final String content;
  final DateTime createdAt;
  final ChatAction action;
  final ChatSendStatus status;

  /// Error text shown under a failed user message.
  final String? error;

  const ChatMessage({
    this.id,
    required this.localId,
    required this.role,
    required this.content,
    required this.createdAt,
    this.action = ChatAction.none,
    this.status = ChatSendStatus.sent,
    this.error,
  });

  bool get isUser => role == ChatRole.user;

  /// Builds a message from a `chat_messages` row or the `message` object of
  /// an `ai-chat` response.
  factory ChatMessage.fromRow(Map<String, dynamic> row, {ChatAction? action}) {
    final id = row['id'];
    final parsedId = id is int ? id : int.tryParse('$id');
    final metadata = row['metadata'];
    final roleName = row['role']?.toString();
    return ChatMessage(
      id: parsedId,
      localId: row['client_message_id']?.toString() ?? 'server-$parsedId',
      role: ChatRole.values.firstWhere(
        (role) => role.name == roleName,
        orElse: () => ChatRole.assistant,
      ),
      content: row['content']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(row['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      action:
          action ??
          (metadata is Map ? ChatAction.fromJson(metadata['action']) : null) ??
          ChatAction.none,
    );
  }

  ChatMessage copyWith({ChatSendStatus? status, String? error}) => ChatMessage(
    id: id,
    localId: localId,
    role: role,
    content: content,
    createdAt: createdAt,
    action: action,
    status: status ?? this.status,
    error: error,
  );
}
