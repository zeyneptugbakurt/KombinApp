import 'package:material_ui/material_ui.dart';

import '../../models/outfit.dart';
import '../../models/social.dart';
import '../../services/outfit_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/outfit_card.dart';
import '../../widgets/outfit_image.dart';

class CollectionsScreen extends StatelessWidget {
  const CollectionsScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni koleksiyon'),
        content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration:
                const InputDecoration(hintText: 'ör. Okul, Düğün, Yaz')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('Oluştur')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await OutfitService().createCollection(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = OutfitService();
    return Scaffold(
      appBar: AppBar(title: const Text('Koleksiyonlarım')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: const Text('Koleksiyon'),
      ),
      body: StreamBuilder<List<OutfitCollection>>(
        stream: service.myCollections(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final cols = snap.data!;
          if (cols.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: const BoxDecoration(
                      color: AppColors.blushSoft, shape: BoxShape.circle),
                  child: const Icon(Icons.collections_bookmark_outlined,
                      size: 30, color: AppColors.blushDark),
                ),
                const SizedBox(height: 12),
                const Text('Kombinlerini gruplamak için koleksiyon oluştur.',
                    style: TextStyle(color: AppColors.muted)),
              ]),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14),
            itemCount: cols.length,
            itemBuilder: (_, i) {
              final c = cols[i];
              return Container(
                decoration: AppDeco.card(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => CollectionDetailScreen(collection: c))),
                  onLongPress: () => confirmDeleteCollection(context, c),
                  child: Stack(fit: StackFit.expand, children: [
                    if (c.coverOutfitId != null)
                      OutfitImage(outfitId: c.coverOutfitId!)
                    else
                      Container(
                        color: AppColors.butterSoft,
                        alignment: Alignment.center,
                        child: const Icon(Icons.folder_open_rounded,
                            size: 40, color: AppColors.blush),
                      ),
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(children: [
                          Expanded(
                            child: Text(c.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink)),
                          ),
                          Pill('${c.outfitIds.length}'),
                        ]),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: IconButton(
                        tooltip: 'Koleksiyonu sil',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.85),
                          foregroundColor: AppColors.blushDark,
                          minimumSize: const Size(34, 34),
                          padding: EdgeInsets.zero,
                        ),
                        iconSize: 18,
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => confirmDeleteCollection(context, c),
                      ),
                    ),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class CollectionDetailScreen extends StatelessWidget {
  final OutfitCollection collection;
  const CollectionDetailScreen({super.key, required this.collection});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(collection.name),
        actions: [
          IconButton(
            tooltip: 'Koleksiyonu sil',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await confirmDeleteCollection(context, collection)) {
                nav.pop();
              }
            },
          ),
        ],
      ),
      body: FutureBuilder<List<Outfit>>(
        future: OutfitService().getMany(collection.outfitIds),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snap.data!;
          if (list.isEmpty) {
            return const Center(child: Text('Bu koleksiyon boş.'));
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.56),
            itemCount: list.length,
            itemBuilder: (_, i) => OutfitCard(outfit: list[i]),
          );
        },
      ),
    );
  }
}

/// Onay sorup koleksiyonu siler. Kombinlerin kendisi silinmez.
Future<bool> confirmDeleteCollection(
    BuildContext context, OutfitCollection c) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Koleksiyon silinsin mi?'),
      content: Text('"${c.name}" koleksiyonu silinecek. '
          'İçindeki kombinler silinmez, sadece bu gruplama kalkar.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil')),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    await OutfitService().deleteCollection(c.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${c.name}" koleksiyonu silindi.')));
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Silinemedi: $e')));
    }
    return false;
  }
}
