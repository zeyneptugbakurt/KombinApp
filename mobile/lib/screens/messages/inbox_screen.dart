import 'package:material_ui/material_ui.dart';

import '../../services/chat_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/user_avatar.dart';
import 'chat_screen.dart';

/// Mesajlar: sohbet listesi.
class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = ChatService();
    final me = service.myUid;
    return Scaffold(
      appBar: AppBar(title: const Text('Mesajlar')),
      body: StreamBuilder<List<Chat>>(
        stream: service.myChats(),
        builder: (context, s) {
          if (s.hasError) return Center(child: Text('Hata: ${s.error}'));
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final chats = s.data!;
          if (chats.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: const BoxDecoration(
                        color: AppColors.blushSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 30,
                        color: AppColors.blushDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Henüz mesajın yok.\nBir profilde "Mesaj" butonuna dokunarak ya da bir kombini paylaşarak sohbet başlat.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: chats.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final c = chats[i];
              final otherId = c.otherId(me);
              final otherName = c.otherName(me);
              final unread = c.unreadFor(me);
              return Container(
                decoration: AppDeco.card(r: 20),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  leading: UserAvatar(
                    uid: otherId,
                    name: otherName,
                    radius: 20,
                  ),
                  title: Text(
                    '@$otherName',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    c.lastText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: unread
                        ? const TextStyle(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700,
                          )
                        : null,
                  ),
                  trailing: unread
                      ? Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(
                            color: AppColors.blushDark,
                            shape: BoxShape.circle,
                          ),
                        )
                      : const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.muted,
                        ),
                  onTap: () => openChat(context, otherId, otherName),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
