import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/outfit.dart';
import '../../services/chat_service.dart';
import '../../services/follow_service.dart';
import '../../services/notification_service.dart';
import '../../services/outfit_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/outfit_card.dart';
import '../messages/inbox_screen.dart';
import '../notifications/notifications_screen.dart';

/// Akış: "Keşfet" (herkesin kombinleri) ve "Takip" (takip ettiklerim).
/// Üstte selamlama ve arama vardır; arama
/// uygulama içinde (gelen liste üzerinde) yapılır.
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _service = OutfitService();
  final _search = TextEditingController();
  String _query = '';

  bool _matches(Outfit o) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return o.description.toLowerCase().contains(q) ||
        o.ownerName.toLowerCase().contains(q) ||
        o.tags.any((t) => t.contains(q)) ||
        o.items.any((it) => it.name.toLowerCase().contains(q));
  }

  // Rozet sayıları (her yeniden çizimde yeni abonelik açılmasın).
  final _notifCount = NotificationService().unreadCount();
  final _msgCount = ChatService().unreadChatCount();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = FirebaseAuth.instance.currentUser?.displayName ?? '';
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Selamlama
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isEmpty ? 'Merhaba!' : 'Merhaba, @$name',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Bugün ne giysen? İlham al, paylaş.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _HeaderButton(
                      tooltip: 'Bildirimler',
                      icon: Icons.notifications_none_rounded,
                      count: _notifCount,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationsScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _HeaderButton(
                      tooltip: 'Mesajlar',
                      icon: Icons.chat_bubble_outline_rounded,
                      // Kaç kişiden okunmamış mesaj geldiği
                      count: _msgCount,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const InboxScreen()),
                      ),
                    ),
                  ],
                ),
              ),
              // Arama
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Kombin, etiket veya kullanıcı ara...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.muted,
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(() {
                              _search.clear();
                              _query = '';
                            }),
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: const BorderSide(color: AppColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: const BorderSide(color: AppColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: const BorderSide(
                        color: AppColors.blushDark,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
              const PillTabBar(
                tabs: [
                  Tab(text: 'Keşfet'),
                  Tab(text: 'Takip'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _OutfitGrid(
                      stream: _service.feed(),
                      filter: _matches,
                      emptyText: 'Henüz kombin yok. İlk kombini sen yükle!',
                    ),
                    StreamBuilder<List<String>>(
                      stream: FollowService().myFollowingIds(),
                      builder: (_, s) {
                        if (s.hasError) {
                          return Center(child: Text('Hata: ${s.error}'));
                        }
                        if (!s.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (s.data!.isEmpty) {
                          return const _Empty(
                            'Henüz kimseyi takip etmiyorsun.\nKeşfet\'ten beğendiğin profilleri takip et!',
                          );
                        }
                        return _OutfitGrid(
                          stream: _service.byOwners(s.data!),
                          filter: _matches,
                          emptyText:
                              'Takip ettiklerin henüz kombin paylaşmamış.',
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutfitGrid extends StatelessWidget {
  final Stream<List<Outfit>> stream;
  final bool Function(Outfit) filter;
  final String emptyText;
  const _OutfitGrid({
    required this.stream,
    required this.filter,
    required this.emptyText,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Outfit>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Hata: ${snap.error}'));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data!;
        if (all.isEmpty) return _Empty(emptyText);
        final outfits = all.where(filter).toList();
        if (outfits.isEmpty) {
          return const _Empty('Aramana uyan kombin bulunamadı.');
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 0.56,
          ),
          itemCount: outfits.length,
          itemBuilder: (_, i) => OutfitCard(outfit: outfits[i]),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) => Center(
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
              Icons.checkroom_outlined,
              size: 32,
              color: AppColors.blushDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    ),
  );
}

/// Üst köşedeki yuvarlak buton; [count] sıfırdan büyükse üstünde sayı çıkar.
class _HeaderButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Stream<int> count;
  final VoidCallback onPressed;

  const _HeaderButton({
    required this.tooltip,
    required this.icon,
    required this.count,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: count,
      builder: (context, s) {
        final n = s.data ?? 0;
        return Badge(
          isLabelVisible: n > 0,
          label: Text(n > 9 ? '9+' : '$n'),
          backgroundColor: AppColors.blushDark,
          textColor: Colors.white,
          offset: const Offset(-2, 2),
          child: IconButton(
            tooltip: tooltip,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.blushSoft,
              fixedSize: const Size(46, 46),
            ),
            icon: Icon(icon, color: AppColors.blushDark),
            onPressed: onPressed,
          ),
        );
      },
    );
  }
}
