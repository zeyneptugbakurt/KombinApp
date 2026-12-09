import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/outfit.dart';
import '../../models/social.dart';
import '../../services/outfit_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/half_star_rating.dart';
import '../../widgets/outfit_image.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/delete_outfit.dart';
import '../profile/profile_screen.dart';
import '../upload/upload_screen.dart' show kCategories;

class OutfitDetailScreen extends StatefulWidget {
  final String outfitId;
  const OutfitDetailScreen({super.key, required this.outfitId});

  @override
  State<OutfitDetailScreen> createState() => _OutfitDetailScreenState();
}

class _OutfitDetailScreenState extends State<OutfitDetailScreen> {
  final _service = OutfitService();
  final _comment = TextEditingController();
  double? _myRating;

  @override
  void initState() {
    super.initState();
    _service.myRating(widget.outfitId).then((v) {
      if (mounted) setState(() => _myRating = v);
    });
  }

  Future<void> _rate(double v) async {
    setState(() => _myRating = v);
    await _service.rate(widget.outfitId, v);
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    _comment.clear();
    await _service.addComment(widget.outfitId, text);
  }

  Future<void> _addToCollection(Outfit outfit) async {
    final cols = await _service.myCollections().first;
    if (!mounted) return;
    if (cols.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Önce Koleksiyonlar sekmesinden bir koleksiyon oluştur.')));
      return;
    }
    final chosen = await showModalBottomSheet<OutfitCollection>(
      context: context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: cols
            .map((c) => ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(c.name),
                  onTap: () => Navigator.pop(ctx, c),
                ))
            .toList(),
      ),
    );
    if (chosen != null) {
      await _service.addToCollection(chosen.id, outfit);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('"${chosen.name}" koleksiyonuna eklendi.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    return StreamBuilder<Outfit>(
      stream: _service.watch(widget.outfitId),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final o = snap.data!;
        final isMine = o.ownerId == myUid;
        return Scaffold(
          appBar: AppBar(
            title: InkWell(
              onTap: () => openProfile(context, o.ownerId, o.ownerName),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                UserAvatar(uid: o.ownerId, name: o.ownerName, radius: 16),
                const SizedBox(width: 8),
                Text('@${o.ownerName}'),
              ]),
            ),
            actions: [
              if (isMine)
                IconButton(
                  tooltip: 'Kombini sil',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    if (await confirmAndDeleteOutfit(context, o.id)) {
                      nav.pop();
                    }
                  },
                ),
              StreamBuilder<bool>(
                stream: _service.isSaved(o.id),
                builder: (_, s) => IconButton(
                  tooltip: 'Kaydet',
                  icon: Icon(s.data == true
                      ? Icons.bookmark
                      : Icons.bookmark_border),
                  onPressed: () => _service.toggleSave(o.id),
                ),
              ),
              IconButton(
                tooltip: 'Koleksiyona ekle',
                icon: const Icon(Icons.create_new_folder_outlined),
                onPressed: () => _addToCollection(o),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: AspectRatio(
                          aspectRatio: 3 / 4,
                          child: OutfitImage(outfitId: o.id)),
                    ),
                    const SizedBox(height: 12),
                    if (o.description.isNotEmpty) Text(o.description),
                    if (o.tags.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        children:
                            o.tags.map((t) => Chip(label: Text('#$t'))).toList(),
                      ),
                    const SizedBox(height: 12),
                    Row(children: [
                      HalfStarRating(value: o.avgRating, size: 22),
                      const SizedBox(width: 8),
                      Text('${o.avgRating.toStringAsFixed(1)} '
                          '(${o.ratingCount} oy)'),
                    ]),
                    if (!isMine) ...[
                      const SizedBox(height: 12),
                      const Text('Senin puanın',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      HalfStarRating(
                          value: _myRating ?? 0, onChanged: _rate, size: 36),
                    ],
                    const SizedBox(height: 16),
                    _AiPanel(ai: o.ai),
                    const SizedBox(height: 16),
                    if (o.items.isNotEmpty) ...[
                      const Text('Parçalar',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w600)),
                      ...o.items.map((it) => _ItemTile(item: it)),
                    ],
                    const Divider(height: 32),
                    const Text('Yorumlar',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    StreamBuilder<List<OutfitComment>>(
                      stream: _service.comments(o.id),
                      builder: (_, cs) {
                        final list = cs.data ?? [];
                        if (list.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text('İlk yorumu sen yaz.',
                                style: TextStyle(color: AppColors.muted)),
                          );
                        }
                        return Column(
                          children: list
                              .map((c) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: GestureDetector(
                                      onTap: () => openProfile(
                                          context, c.userId, c.userName),
                                      child: UserAvatar(
                                          uid: c.userId, name: c.userName),
                                    ),
                                    title: Text('@${c.userName}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    subtitle: Text(c.text),
                                  ))
                              .toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _comment,
                        decoration:
                            const InputDecoration(hintText: 'Yorum yaz...'),
                        onSubmitted: (_) => _sendComment(),
                      ),
                    ),
                    IconButton(
                        icon: const Icon(Icons.send_rounded,
                            color: AppColors.blushDark),
                        onPressed: _sendComment),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ItemTile extends StatelessWidget {
  final OutfitItem item;
  const _ItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      kCategories[item.category] ?? item.category,
      if (item.storeName != null) item.storeName!,
      if (item.source == 'ai')
        'AI önerisi${item.confidence != null ? ' %${(item.confidence! * 100).round()}' : ''}',
    ].join(' · ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
          item.source == 'ai' ? Icons.auto_awesome : Icons.checkroom_outlined,
          color: AppColors.blushDark),
      title: Text(item.name),
      subtitle: Text(subtitle),
      trailing: item.link == null
          ? null
          : IconButton(
              icon: const Icon(Icons.open_in_new),
              onPressed: () => launchUrl(Uri.parse(item.link!),
                  mode: LaunchMode.externalApplication),
            ),
    );
  }
}

class _AiPanel extends StatelessWidget {
  final AiAnalysis? ai;
  const _AiPanel({required this.ai});

  Color _hex(String hex) =>
      Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.butter.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ai == null
          ? const Row(children: [
              Icon(Icons.auto_awesome, color: AppColors.blushDark),
              SizedBox(width: 8),
              Expanded(child: Text('AI analizi bekleniyor...')),
            ])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.auto_awesome, color: AppColors.blushDark),
                  const SizedBox(width: 8),
                  Text('AI puanı: ${ai!.score.toStringAsFixed(1)} / 5',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                ]),
                const SizedBox(height: 8),
                _bar('Renk uyumu', ai!.colorHarmony),
                _bar('Trend uyumu', ai!.trend),
                const SizedBox(height: 8),
                Row(
                  children: ai!.palette
                      .map((h) => Container(
                            width: 28,
                            height: 28,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: _hex(h),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ))
                      .toList(),
                ),
                ...ai!.notes.map((n) => Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('• $n'),
                    )),
              ],
            ),
    );
  }

  Widget _bar(String label, double v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 100, child: Text(label)),
          Expanded(
            child: LinearProgressIndicator(
              value: v.clamp(0, 1),
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: Colors.white,
              color: AppColors.blushDark,
            ),
          ),
          const SizedBox(width: 8),
          Text('%${(v * 100).round()}'),
        ]),
      );
}
