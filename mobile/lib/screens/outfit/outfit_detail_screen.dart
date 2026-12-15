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
import '../../widgets/share_outfit.dart';
import '../messages/chat_screen.dart';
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
  final _commentFocus = FocusNode();
  double? _myRating;

  /// Yanıt verilen yorum (null = normal yorum).
  OutfitComment? _replyTo;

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
    // Yanıtlar her zaman ana yoruma bağlanır (tek seviye).
    final parentId = _replyTo == null
        ? null
        : (_replyTo!.parentId ?? _replyTo!.id);
    final replyToUid = _replyTo?.userId;
    _comment.clear();
    setState(() => _replyTo = null);
    await _service.addComment(
      widget.outfitId,
      text,
      parentId: parentId,
      replyToUid: replyToUid,
    );
  }

  void _startReply(OutfitComment c) {
    setState(() => _replyTo = c);
    _comment.text = '@${c.userName} ';
    _comment.selection = TextSelection.collapsed(offset: _comment.text.length);
    _commentFocus.requestFocus();
  }

  @override
  void dispose() {
    _comment.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  Future<void> _addToCollection(Outfit outfit) async {
    final cols = await _service.myCollections().first;
    if (!mounted) return;
    if (cols.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Önce Koleksiyonlar sekmesinden bir koleksiyon oluştur.',
          ),
        ),
      );
      return;
    }
    final chosen = await showModalBottomSheet<OutfitCollection>(
      context: context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: cols
            .map(
              (c) => ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(c.name),
                onTap: () => Navigator.pop(ctx, c),
              ),
            )
            .toList(),
      ),
    );
    if (chosen != null) {
      await _service.addToCollection(chosen.id, outfit);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${chosen.name}" koleksiyonuna eklendi.')),
        );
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
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final o = snap.data!;
        final isMine = o.ownerId == myUid;
        return Scaffold(
          appBar: AppBar(
            centerTitle: false,
            titleSpacing: 0,
            title: OwnerTitle(
              name: o.ownerName,
              avatar: UserAvatar(
                uid: o.ownerId,
                name: o.ownerName,
                radius: 16,
              ),
              onTap: () => openProfile(context, o.ownerId, o.ownerName),
            ),
            actions: [
              if (isMine)
                IconButton(
                  visualDensity: VisualDensity.compact,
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
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Kaydet',
                  icon: Icon(
                    s.data == true ? Icons.bookmark : Icons.bookmark_border,
                  ),
                  onPressed: () => _service.toggleSave(o.id),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Paylaş',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => showShareOutfitSheet(context, o),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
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
                      borderRadius: BorderRadius.circular(26),
                      child: AspectRatio(
                        aspectRatio: 3 / 4,
                        child: OutfitImage(outfitId: o.id),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (o.description.isNotEmpty)
                      Text(
                        o.description,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.35,
                          color: AppColors.ink,
                        ),
                      ),
                    if (o.tags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: o.tags
                            .map(
                              (t) => Pill(
                                '#$t',
                                background: AppColors.butterSoft,
                                foreground: AppColors.ink,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: AppDeco.card(r: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              HalfStarRating(value: o.avgRating, size: 22),
                              const SizedBox(width: 8),
                              Text(
                                o.avgRating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '(${o.ratingCount} oy)',
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ],
                          ),
                          if (!isMine) ...[
                            const Divider(height: 24),
                            const Text(
                              'Senin puanın',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            HalfStarRating(
                              value: _myRating ?? 0,
                              onChanged: _rate,
                              size: 36,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _AiPanel(ai: o.ai),
                    if (!isMine) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => openChat(
                          context,
                          o.ownerId,
                          o.ownerName,
                          outfitId: o.id,
                          text:
                              'Merhaba! Bu kombindeki parçaların '
                              'linklerini paylaşır mısın?',
                        ),
                        icon: const Icon(Icons.chat_bubble_outline_rounded),
                        label: const Text('Parça linklerini özelden sor'),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (o.items.isNotEmpty) ...[
                      const SectionTitle('Parçalar'),
                      const SizedBox(height: 4),
                      ...o.items.map((it) => _ItemTile(item: it)),
                    ],
                    const Divider(height: 32),
                    const SectionTitle('Yorumlar'),
                    StreamBuilder<List<OutfitComment>>(
                      stream: _service.comments(o.id),
                      builder: (_, cs) {
                        final list = cs.data ?? [];
                        if (list.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'İlk yorumu sen yaz.',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          );
                        }
                        // Ana yorumlar ve altlarında yanıtları.
                        final ids = list.map((c) => c.id).toSet();
                        final tops = list
                            .where(
                              (c) =>
                                  c.parentId == null ||
                                  !ids.contains(c.parentId),
                            )
                            .toList();
                        final children = <Widget>[];
                        for (final c in tops) {
                          children.add(
                            _CommentTile(
                              comment: c,
                              myUid: myUid,
                              onLike: () => _service.toggleCommentLike(o.id, c),
                              onReply: () => _startReply(c),
                            ),
                          );
                          for (final r in list.where(
                            (x) => x.parentId == c.id,
                          )) {
                            children.add(
                              Padding(
                                padding: const EdgeInsets.only(left: 44),
                                child: _CommentTile(
                                  comment: r,
                                  myUid: myUid,
                                  small: true,
                                  onLike: () =>
                                      _service.toggleCommentLike(o.id, r),
                                  onReply: () => _startReply(r),
                                ),
                              ),
                            );
                          }
                        }
                        return Column(children: children);
                      },
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_replyTo != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.reply_rounded,
                                size: 16,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '@${_replyTo!.userName} yorumuna yanıt',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => setState(() {
                                  _replyTo = null;
                                  _comment.clear();
                                }),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _comment,
                              focusNode: _commentFocus,
                              decoration: InputDecoration(
                                hintText: 'Yorum yaz...',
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
                              onSubmitted: (_) => _sendComment(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.blushDark,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.send_rounded),
                            onPressed: _sendComment,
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
      },
    );
  }
}

/// Tek yorum satırı: avatar, ad, metin, beğen (kalp + sayı) ve Yanıtla.
class _CommentTile extends StatelessWidget {
  final OutfitComment comment;
  final String? myUid;
  final bool small;
  final VoidCallback onLike;
  final VoidCallback onReply;
  const _CommentTile({
    required this.comment,
    required this.myUid,
    required this.onLike,
    required this.onReply,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = comment;
    final liked = myUid != null && c.likedBy.contains(myUid);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => openProfile(context, c.userId, c.userName),
            child: UserAvatar(
              uid: c.userId,
              name: c.userName,
              radius: small ? 13 : 17,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '@${c.userName}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(c.text, style: const TextStyle(height: 1.3)),
                const SizedBox(height: 2),
                InkWell(
                  onTap: onReply,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Yanıtla',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onLike,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                children: [
                  Icon(
                    liked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 18,
                    color: liked ? AppColors.blushDark : AppColors.muted,
                  ),
                  if (c.likedBy.isNotEmpty)
                    Text(
                      '${c.likedBy.length}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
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
        color: AppColors.blushDark,
      ),
      title: Text(item.name),
      subtitle: Text(subtitle),
      trailing: item.link == null
          ? null
          : IconButton(
              icon: const Icon(Icons.open_in_new),
              onPressed: () => launchUrl(
                Uri.parse(item.link!),
                mode: LaunchMode.externalApplication,
              ),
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
      padding: const EdgeInsets.all(16),
      decoration: AppDeco.card(r: 20, color: AppColors.butterSoft),
      child: ai == null
          ? const Row(
              children: [
                Icon(Icons.auto_awesome, color: AppColors.blushDark),
                SizedBox(width: 8),
                Expanded(child: Text('AI analizi bekleniyor...')),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: AppColors.blushDark),
                    const SizedBox(width: 8),
                    Text(
                      'AI puanı: ${ai!.score.toStringAsFixed(1)} / 5',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _bar('Renk uyumu', ai!.colorHarmony),
                _bar('Trend uyumu', ai!.trend),
                const SizedBox(height: 8),
                Row(
                  children: ai!.palette
                      .map(
                        (h) => Container(
                          width: 28,
                          height: 28,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: _hex(h),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      )
                      .toList(),
                ),
                ...ai!.notes.map(
                  (n) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('• $n'),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _bar(String label, double v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(width: 100, child: Text(label)),
        Expanded(
          child: LinearProgressIndicator(
            value: v.clamp(0, 1),
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            backgroundColor: AppColors.blushSoft,
            color: AppColors.blushDark,
          ),
        ),
        const SizedBox(width: 8),
        Text('%${(v * 100).round()}'),
      ],
    ),
  );
}
