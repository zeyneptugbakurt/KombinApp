import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/chat_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/outfit_image.dart';
import '../../widgets/user_avatar.dart';
import '../outfit/outfit_detail_screen.dart';

/// [otherUid] kişisiyle sohbeti açar. [outfitId] verilirse o kombin mesaja
/// eklenmiş olarak gelir; [text] kutuya hazır yazılır (ör. link sorma).
void openChat(
  BuildContext context,
  String otherUid,
  String otherName, {
  String? outfitId,
  String? text,
}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChatScreen(
        otherUid: otherUid,
        otherName: otherName,
        attachOutfitId: outfitId,
        initialText: text,
      ),
    ),
  );
}

class ChatScreen extends StatefulWidget {
  final String otherUid;
  final String otherName;
  final String? attachOutfitId;
  final String? initialText;
  const ChatScreen({
    super.key,
    required this.otherUid,
    required this.otherName,
    this.attachOutfitId,
    this.initialText,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _service = ChatService();
  late final _text = TextEditingController(text: widget.initialText ?? '');
  late String? _attach = widget.attachOutfitId;
  bool _sending = false;
  StreamSubscription<bool>? _unreadSub;

  @override
  void initState() {
    super.initState();
    // Sohbet açıkken gelen her mesaj okundu sayılır.
    final chatId = ChatService.chatIdFor(_service.myUid, widget.otherUid);
    _unreadSub = _service.hasUnread(chatId).listen((u) {
      if (u) _service.markRead(chatId);
    });
  }

  Future<void> _send() async {
    if (_sending) return;
    final text = _text.text.trim();
    if (text.isEmpty && _attach == null) return;
    setState(() => _sending = true);
    try {
      await _service.send(
        otherUid: widget.otherUid,
        otherName: widget.otherName,
        text: text,
        outfitId: _attach,
      );
      _text.clear();
      if (mounted) setState(() => _attach = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gönderilemedi: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _unreadSub?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = _service.myUid;
    final chatId = ChatService.chatIdFor(me, widget.otherUid);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(
              uid: widget.otherUid,
              name: widget.otherName,
              radius: 16,
            ),
            const SizedBox(width: 8),
            Text('@${widget.otherName}'),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _service.messages(chatId),
              builder: (context, s) {
                if (s.hasError) return Center(child: Text('Hata: ${s.error}'));
                final list = s.data ?? const <ChatMessage>[];
                if (list.isEmpty) {
                  return const Center(
                    child: Text(
                      'İlk mesajı sen gönder.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  );
                }
                // En yeni mesaj altta görünsün diye ters liste.
                final items = list.reversed.toList();
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  itemCount: items.length,
                  itemBuilder: (_, i) =>
                      _Bubble(msg: items[i], mine: items[i].senderId == me),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.6),
                border: Border(
                  top: BorderSide(color: Colors.white.withValues(alpha: 0.9)),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_attach != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 42,
                              height: 56,
                              child: OutfitImage(outfitId: _attach!),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Kombin eklendi',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Kaldır',
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.muted,
                            ),
                            onPressed: () => setState(() => _attach = null),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _text,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: 'Mesaj yaz...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: const BorderSide(
                                color: AppColors.line,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: const BorderSide(
                                color: AppColors.line,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.blushDark,
                          foregroundColor: Colors.white,
                        ),
                        icon: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                        onPressed: _send,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage msg;
  final bool mine;
  const _Bubble({required this.msg, required this.mine});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(mine ? 18 : 4),
      bottomRight: Radius.circular(mine ? 4 : 18),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.72,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: mine
                ? AppColors.blushDark
                : Colors.white.withValues(alpha: 0.75),
            borderRadius: radius,
            border: mine
                ? null
                : Border.all(color: Colors.white.withValues(alpha: 0.95)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (msg.outfitId != null)
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          OutfitDetailScreen(outfitId: msg.outfitId!),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 150,
                      height: 200,
                      child: OutfitImage(outfitId: msg.outfitId!),
                    ),
                  ),
                ),
              if (msg.outfitId != null && msg.text.isNotEmpty)
                const SizedBox(height: 6),
              if (msg.text.isNotEmpty)
                Text(
                  msg.text,
                  style: TextStyle(
                    color: mine ? Colors.white : AppColors.ink,
                    height: 1.3,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
