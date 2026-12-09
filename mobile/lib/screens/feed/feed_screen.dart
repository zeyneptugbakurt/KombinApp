import 'package:material_ui/material_ui.dart';

import '../../models/outfit.dart';
import '../../services/follow_service.dart';
import '../../services/outfit_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/outfit_card.dart';

/// Akış: "Keşfet" (herkesin kombinleri) ve "Takip" (takip ettiklerim).
class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = OutfitService();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kombin'),
          bottom: const TabBar(
            indicatorColor: AppColors.blushDark,
            labelColor: AppColors.ink,
            tabs: [Tab(text: 'Keşfet'), Tab(text: 'Takip')],
          ),
        ),
        body: TabBarView(children: [
          _OutfitGrid(
            stream: service.feed(),
            emptyText: 'Henüz kombin yok. İlk kombini sen yükle!',
          ),
          StreamBuilder<List<String>>(
            stream: FollowService().myFollowingIds(),
            builder: (_, s) {
              if (s.hasError) return Center(child: Text('Hata: ${s.error}'));
              if (!s.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (s.data!.isEmpty) {
                return const _Empty(
                    'Henüz kimseyi takip etmiyorsun.\nKeşfet\'ten beğendiğin profilleri takip et!');
              }
              return _OutfitGrid(
                stream: service.byOwners(s.data!),
                emptyText: 'Takip ettiklerin henüz kombin paylaşmamış.',
              );
            },
          ),
        ]),
      ),
    );
  }
}

class _OutfitGrid extends StatelessWidget {
  final Stream<List<Outfit>> stream;
  final String emptyText;
  const _OutfitGrid({required this.stream, required this.emptyText});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Outfit>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Hata: ${snap.error}'));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final outfits = snap.data!;
        if (outfits.isEmpty) return _Empty(emptyText);
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.58,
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
          child: Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted)),
        ),
      );
}
