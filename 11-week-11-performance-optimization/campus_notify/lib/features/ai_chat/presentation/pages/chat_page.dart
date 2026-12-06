import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../routes.dart';
import '../../../ai_chat/domain/entities/chat_message.dart';
import '../providers/ai_chat_providers.dart';

/// Halaman chat dengan asisten AI. Saat AI tidak tersedia, jawaban
/// datang dari data lokal (badge "Mode offline") — bukan error kosong.
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    _controller.clear();
    await ref.read(aiChatProvider.notifier).send(text);

    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Minggu 11: halaman TIDAK lagi watch seluruh AiChatState. Setiap subtree
    // kecil watch hanya bidangnya sendiri (select) supaya toggle isSending
    // tidak me-rebuild banner, daftar, dan input bar sekaligus.
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten AI Kampus'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan API Key',
            onPressed: () => context.go(RoutePaths.aiSettings),
            icon: const Icon(Icons.key),
          ),
        ],
      ),
      body: Column(
        children: [
          const _ApiKeyBanner(),
          Expanded(child: _MessageList(scrollController: _scrollController)),
          _InputBar(controller: _controller, onSend: _send),
        ],
      ),
    );
  }
}

class _ApiKeyBanner extends ConsumerWidget {
  const _ApiKeyBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configured = ref.watch(
      aiChatProvider.select((s) => s.apiKeyConfigured),
    );
    if (configured) return const SizedBox.shrink();

    return Material(
      color: Colors.orange.shade100,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'API key AI belum diatur — jawaban dari data lokal.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageList extends ConsumerWidget {
  const _MessageList({required this.scrollController});

  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(aiChatProvider.select((s) => s.messages));
    final isSending = ref.watch(aiChatProvider.select((s) => s.isSending));

    // RepaintBoundary: repaint bubble statis terisolasi dari animasi
    // spinner di bawahnya (teknik C codelab minggu 11).
    return RepaintBoundary(
      child: ListView.builder(
        controller: scrollController,
        padding: const EdgeInsets.all(12),
        itemCount: messages.length + (isSending ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= messages.length) {
            return const _TypingIndicator();
          }
          return _MessageBubble(message: messages[index]);
        },
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: isUser ? Colors.blue.shade100 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.text),
            if (message.isFallback)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.wifi_off, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'Mode offline',
                      style: TextStyle(fontSize: 11, color: Colors.brown),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

class _InputBar extends ConsumerWidget {
  const _InputBar({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Hanya rebuild saat bidang isSending berubah — bukan seluruh state.
    final enabled = !ref.watch(aiChatProvider.select((s) => s.isSending));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('chat-input'),
                controller: controller,
                enabled: enabled,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: const InputDecoration(
                  hintText: 'Tanya seputar kampus...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const ValueKey('chat-send'),
              onPressed: enabled ? onSend : null,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
