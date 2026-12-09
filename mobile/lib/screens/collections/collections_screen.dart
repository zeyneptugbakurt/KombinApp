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
        backgroundColor: AppColors.blushDark,
        foregroundColor: Colors.white,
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
            return const Center(
                child: Text('Kombinlerini gruplamak için koleksiyon oluştur.'));
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12),
            itemCount: cols.length,
            itemBuilder: (_, i) {
              final c = cols[i];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => CollectionDetailScreen(collection: c))),
                  onLongPress: () => service.deleteCollection(c.id),
                  child: Stack(fit: StackFit.expand, children: [
                    if (c.coverOutfitId != null)
                      OutfitImage(outfitId: c.coverOutfitId!)
                    else
                      Container(color: AppColors.butter.withValues(alpha: 0.4)),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: Container(
                        width: double.infinity,
                        color: Colors.white.withValues(alpha: 0.85),
                        padding: const EdgeInsets.all(8),
                        child: Text('${c.name} (${c.outfitIds.length})',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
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
      appBar: AppBar(title: Text(collection.name)),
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
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.58),
            itemCount: list.length,
            itemBuilder: (_, i) => OutfitCard(outfit: list[i]),
          );
        },
      ),
    );
  }
}
