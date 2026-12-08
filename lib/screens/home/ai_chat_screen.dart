import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_language.dart';
import '../../models/chat_message.dart';
import '../../services/ai_chat_service.dart';
import '../../widgets/custom_bottom_sheet.dart';
import '../../widgets/formatted_chat_text.dart';
import '../../widgets/staggered_reveal.dart';
import 'reservation_flow_screen.dart';

const _teal = Color(0xFF008F87);
const _tealLight = Color(0xFFD4F5F3);
const _ink = Color(0xFF0E2C2F);
const _muted = Color(0xFF6F8D91);
const _danger = Color(0xFFC62828);
const _bubbleText = TextStyle(color: _ink, fontSize: 13.5, height: 1.45);

const _consentKey = 'ai_chat_consent_v1';
const _whatsAppNumber = '6281645460939';

/// Must match `_clinicLocation.name` in reservation_flow_screen.dart, which
/// derives the city from this name.
const _malangClinicName = 'Klinik Kedota Malang';

/// Maps an `open_booking` prefill to ReservationFlowScreen's
/// (initialServiceType, initialClinic). Returns nulls when the service or
/// city is unknown, so the patient picks it in the form.
@visibleForTesting
(String?, String?) bookingTargetFor(
  ChatAction action,
  String Function(String city) homeCareLabel,
) {
  final city = action.city;
  final service = action.serviceType;
  if (city == null || city == 'Malang') {
    return switch (service) {
      'Klinik' => ('Klinik', _malangClinicName),
      'Home Care' when city != null => ('Home Care', homeCareLabel(city)),
      _ => (null, null),
    };
  }
  // Outside Malang only Home Care exists.
  return ('Home Care', homeCareLabel(city));
}

class AiChatScreen extends StatefulWidget {
  final AiChatService? service;

  /// Skips the first-use notice; for tests.
  final bool skipConsent;

  const AiChatScreen({super.key, this.service, this.skipConsent = false});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  late final AiChatService _service = widget.service ?? AiChatService();
  final _input = TextEditingController();
  final List<ChatMessage> _messages = [];
  String? _conversationId;
  bool _loadingHistory = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!widget.skipConsent && !await _ensureConsent()) return;
    await _loadHistory();
  }

  /// Shows the third-party AI notice once. Declining leaves the screen.
  Future<bool> _ensureConsent() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_consentKey) == true) return true;
    } catch (error) {
      debugPrint('AI chat consent read failed: $error');
    }
    if (!mounted) return false;

    final accepted = await CustomBottomSheet.show<bool>(
      context,
      type: BottomSheetType.info,
      title: t(context, 'aiChatConsentTitle'),
      subtitle: t(context, 'aiChatConsentBody'),
      primaryButtonText: t(context, 'aiChatConsentAccept'),
      onPrimaryPressed: () => Navigator.of(context).pop(true),
      secondaryButtonText: t(context, 'cancel'),
      onSecondaryPressed: () => Navigator.of(context).pop(false),
      isDismissible: false,
      enableDrag: false,
    );
    if (accepted == true) {
      try {
        await prefs?.setBool(_consentKey, true);
      } catch (error) {
        debugPrint('AI chat consent save failed: $error');
      }
      return true;
    }
    if (mounted) Navigator.of(context).pop();
    return false;
  }

  Future<void> _loadHistory() async {
    try {
      final id = await _service.latestConversationId();
      final history = id == null
          ? const <ChatMessage>[]
          : await _service.loadHistory(id);
      if (!mounted) return;
      setState(() {
        _conversationId = id;
        _messages
          ..clear()
          ..addAll(history);
      });
    } catch (error) {
      // Without history the patient can still start a new conversation.
      debugPrint('AI chat history load failed: $error');
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  String get _languageCode =>
      AppLanguageScope.current(context) == AppLanguage.en ? 'en' : 'id';

  void _replace(String localId, ChatMessage updated) {
    final index = _messages.indexWhere((m) => m.localId == localId);
    if (index >= 0) _messages[index] = updated;
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending || _loadingHistory) return;
    if (preset == null) _input.clear();
    final message = ChatMessage(
      localId: AiChatService.newClientMessageId(),
      role: ChatRole.user,
      content: text,
      createdAt: DateTime.now(),
      status: ChatSendStatus.sending,
    );
    setState(() => _messages.add(message));
    await _deliver(message);
  }

  /// Retries with the same client id, so a reply the server already stored
  /// is returned instead of asking the AI again.
  Future<void> _retry(ChatMessage message) async {
    if (_sending) return;
    setState(
      () => _replace(
        message.localId,
        message.copyWith(status: ChatSendStatus.sending),
      ),
    );
    await _deliver(message);
  }

  Future<void> _deliver(ChatMessage message) async {
    final language = _languageCode;
    setState(() => _sending = true);
    try {
      final reply = await _service.send(
        conversationId: _conversationId,
        clientMessageId: message.localId,
        text: message.content,
        language: language,
      );
      if (!mounted) return;
      setState(() {
        _conversationId = reply.conversationId;
        _replace(
          message.localId,
          message.copyWith(status: ChatSendStatus.sent),
        );
        _messages.add(reply.message);
      });
    } on AiChatException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.error == AiChatError.conversationNotFound ||
            error.error == AiChatError.conversationClosed) {
          _conversationId = null;
        }
        _replace(
          message.localId,
          message.copyWith(
            status: ChatSendStatus.failed,
            error: _errorText(error),
          ),
        );
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _errorText(AiChatException error) => switch (error.error) {
    AiChatError.rateLimited => t(
      context,
      'aiChatErrorRateLimited',
    ).replaceFirst('{seconds}', '${error.retryAfterSeconds ?? 60}'),
    AiChatError.inProgress => t(context, 'aiChatErrorInProgress'),
    AiChatError.aiTimeout => t(context, 'aiChatErrorTimeout'),
    AiChatError.aiUnavailable => t(context, 'aiChatErrorUnavailable'),
    AiChatError.network => t(context, 'aiChatErrorNetwork'),
    AiChatError.unauthorized => t(context, 'aiChatErrorSession'),
    AiChatError.accountInactive => t(context, 'aiChatErrorInactive'),
    _ => t(context, 'aiChatErrorGeneric'),
  };

  void _newConversation() {
    if (_sending) return;
    setState(() {
      _conversationId = null;
      _messages.clear();
    });
  }

  Future<void> _openBooking(ChatAction action) async {
    final (serviceType, clinic) = bookingTargetFor(
      action,
      (city) => t(context, 'homeCareCity').replaceFirst('{city}', city),
    );
    await Navigator.of(context).push(
      buildSmoothRoute(
        ReservationFlowScreen(
          initialServiceType: serviceType,
          initialClinic: clinic,
          initialComplaint: action.complaint,
        ),
      ),
    );
  }

  Future<void> _openWhatsApp() async {
    final text = Uri.encodeComponent(t(context, 'aiChatWhatsAppPrefill'));
    final failedText = t(context, 'aiChatWhatsAppFailed');
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('https://wa.me/$_whatsAppNumber?text=$text'),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('WhatsApp launch failed: $error');
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failedText)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F9F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFEAF2F2)),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: Color(0xFF00A79D),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.support_agent_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t(context, 'aiChatHeaderBrand'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                  Text(
                    t(context, 'aiChatHeaderRole'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: t(context, 'aiChatNewConversation'),
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _messages.isEmpty || _sending ? null : _newConversation,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(child: _buildBody()),
            _Composer(
              controller: _input,
              enabled: !_loadingHistory,
              sending: _sending,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loadingHistory) {
      return const Center(child: CircularProgressIndicator(color: _teal));
    }
    if (_messages.isEmpty) {
      return _EmptyState(onSuggestion: _send);
    }
    final extra = _sending ? 1 : 0;
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      itemCount: _messages.length + extra,
      itemBuilder: (context, index) {
        if (index < extra) return const _TypingIndicator();
        final message = _messages[_messages.length - 1 - (index - extra)];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: _Bubble(
            key: ValueKey(message.localId),
            message: message,
            onRetry: message.status == ChatSendStatus.failed && !_sending
                ? () => _retry(message)
                : null,
            onBooking: message.action.isBooking
                ? () => _openBooking(message.action)
                : null,
            onWhatsApp: message.action.isWhatsApp ? _openWhatsApp : null,
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final ValueChanged<String> onSuggestion;
  const _EmptyState({required this.onSuggestion});

  @override
  Widget build(BuildContext context) {
    final suggestions = [
      t(context, 'aiChatSuggestionPrice'),
      t(context, 'aiChatSuggestionSchedule'),
      t(context, 'aiChatSuggestionLocation'),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(26, 32, 26, 24),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _tealLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.support_agent_rounded,
              color: _teal,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          t(context, 'aiChatGreeting'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          t(context, 'aiChatGreetingDesc'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: _muted, height: 1.5),
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final suggestion in suggestions)
              ActionChip(
                label: Text(suggestion),
                onPressed: () => onSuggestion(suggestion),
                backgroundColor: Colors.white,
                side: const BorderSide(color: _tealLight, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                labelStyle: const TextStyle(
                  color: _teal,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onRetry;
  final VoidCallback? onBooking;
  final VoidCallback? onWhatsApp;

  const _Bubble({
    super.key,
    required this.message,
    this.onRetry,
    this.onBooking,
    this.onWhatsApp,
  });

  String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final failed = message.status == ChatSendStatus.failed;
    const radius = Radius.circular(18);
    const tail = Radius.circular(4);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, animVal, child) => Opacity(
        opacity: animVal,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - animVal)),
          child: child,
        ),
      ),
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.8,
          ),
          child: Column(
            crossAxisAlignment: isUser
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Opacity(
                opacity: message.status == ChatSendStatus.sending ? 0.72 : 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: radius,
                      topRight: radius,
                      bottomLeft: isUser ? radius : tail,
                      bottomRight: isUser ? tail : radius,
                    ),
                    border: Border.all(
                      color: failed
                          ? _danger.withValues(alpha: 0.35)
                          : const Color(0xFFEBF2F2),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _ink.withValues(alpha: 0.045),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  // Only AI replies are formatted; what the patient typed
                  // is shown exactly as written.
                  child: message.role == ChatRole.assistant
                      ? FormattedChatText(
                          message.content,
                          style: _bubbleText,
                          accentColor: _teal,
                          mutedColor: _muted,
                        )
                      : SelectableText(message.content, style: _bubbleText),
                ),
              ),
              const SizedBox(height: 4),
              if (failed)
                InkWell(
                  onTap: onRetry,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 14,
                          color: _danger,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${message.error ?? t(context, 'aiChatErrorGeneric')} '
                            '${t(context, 'aiChatTapToRetry')}',
                            style: const TextStyle(
                              color: _danger,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _time(message.createdAt),
                        style: const TextStyle(color: _muted, fontSize: 10.5),
                      ),
                      if (isUser) ...[
                        const SizedBox(width: 4),
                        Icon(
                          message.status == ChatSendStatus.sending
                              ? Icons.done_rounded
                              : Icons.done_all_rounded,
                          size: 14,
                          color: message.status == ChatSendStatus.sent
                              ? const Color(0xFF2B90D9)
                              : _muted,
                        ),
                      ],
                    ],
                  ),
                ),
              if (onBooking != null || onWhatsApp != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: onBooking != null
                      ? FilledButton.icon(
                          onPressed: onBooking,
                          icon: const Icon(Icons.event_available_rounded),
                          label: Text(t(context, 'aiChatActionBooking')),
                          style: FilledButton.styleFrom(
                            backgroundColor: _teal,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        )
                      : OutlinedButton.icon(
                          onPressed: onWhatsApp,
                          icon: const Icon(Icons.chat_rounded),
                          label: Text(t(context, 'aiChatActionWhatsApp')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _teal,
                            side: const BorderSide(color: _teal, width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: t(context, 'aiChatTyping'),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: const BoxDecoration(
                      color: _muted,
                      shape: BoxShape.circle,
                    ),
                  )
                  .animate(onPlay: (controller) => controller.repeat())
                  .fadeIn(duration: 300.ms, delay: (i * 150).ms)
                  .then()
                  .fadeOut(duration: 300.ms),
          ],
        ),
      ),
    ),
  );
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;
  final bool sending;
  final ValueChanged<String?> onSend;

  const _Composer({
    required this.controller,
    required this.enabled,
    required this.sending,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.transparent,
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
    child: Container(
      padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFE7F0F0)),
        boxShadow: [
          BoxShadow(
            color: _ink.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              minLines: 1,
              maxLines: 4,
              maxLength: AiChatService.maxMessageLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: t(context, 'aiChatInputHint'),
                hintStyle: const TextStyle(color: _muted, fontSize: 13.5),
                counterText: '',
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 6),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final canSend =
                  enabled && !sending && value.text.trim().isNotEmpty;
              return IconButton(
                tooltip: t(context, 'aiChatSend'),
                onPressed: canSend ? () => onSend(null) : null,
                icon: Icon(
                  Icons.send_rounded,
                  color: canSend ? const Color(0xFF00A79D) : _muted,
                  size: 21,
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}
