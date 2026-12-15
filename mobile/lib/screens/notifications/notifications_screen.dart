import 'package:material_ui/material_ui.dart';

import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/user_avatar.dart';
import '../outfit/outfit_detail_screen.dart';
import '../profile/profile_screen.dart';

/// "5 dk önce" gibi kısa zaman yazısı.
String zamanOnce(DateTime? t) {
  if (t == null) return 'şimdi';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'şimdi';
  if (d.inMinutes < 60) return '${d.inMinutes} dk önce';
  if (d.inHours < 24) return '${d.inHours} sa önce';
  if (d.inDays < 7) return '${d.inDays} gün önce';
  return '${t.day}.${t.month}.${t.year}';
}

/// Bildirim kutusu: takip, yorum, yanıt, puan ve beğeni bildirimleri.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _service = NotificationService();

  @override
  void initState() {
    super.initState();
    // Okunmamışlar ekranda bir an vurgulu görünsün, sonra okundu sayılsın.
    Future.delayed(const Duration(milliseconds: 1500), _service.markAllRead);
  }

  IconData _icon(String type) => switch (type) {
    NotificationType.follow => Icons.person_add_alt_1_rounded,
    NotificationType.comment => Icons.chat_bubble_outline_rounded,
    NotificationType.reply => Icons.reply_rounded,
    NotificationType.rating => Icons.star_rounded,
    NotificationType.like => Icons.favorite_rounded,
    _ => Icons.notifications_none_rounded,
  };

  void _open(AppNotification n) {
    if (n.outfitId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OutfitDetailScreen(outfitId: n.outfitId!),
        ),
      );
    } else {
      openProfile(context, n.fromUid, n.fromName);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bildirimler')),
      body: StreamBuilder<List<AppNotification>>(
        stream: _service.mine(),
        builder: (context, s) {
          if (s.hasError) return Center(child: Text('Hata: ${s.error}'));
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = s.data!;
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Henüz bildirimin yok.\nBiri seni takip ettiğinde, kombinine yorum yaptığında ya da puan verdiğinde burada görünecek.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final n = list[i];
              return Container(
                decoration: n.read
                    ? AppDeco.card(r: 20)
                    : AppDeco.card(
                        r: 20,
                        color: AppColors.blushSoft.withValues(alpha: 0.85),
                      ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  leading: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      UserAvatar(uid: n.fromUid, name: n.fromName, radius: 20),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _icon(n.type),
                            size: 13,
                            color: n.type == NotificationType.rating
                                ? AppColors.star
                                : AppColors.blushDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  title: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '@${n.fromName} ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: n.message),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    zamanOnce(n.createdAt),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                  onTap: () => _open(n),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
