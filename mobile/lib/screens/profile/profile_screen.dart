import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/outfit.dart';
import '../../services/auth_service.dart';
import '../../services/follow_service.dart';
import '../../services/outfit_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/delete_outfit.dart';
import '../../widgets/outfit_card.dart';
import '../../widgets/user_avatar.dart';
import '../messages/chat_screen.dart';
import 'follow_list_screen.dart';

/// Bir kullanıcının profilini yeni sayfada açar.
void openProfile(BuildContext context, String uid, String username) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ProfileScreen(uid: uid, username: username),
    ),
  );
}

/// Profil ekranı. [uid] verilmezse giriş yapan kullanıcının kendi profili:
/// fotoğraf değiştirme, Kaydedilenler sekmesi, çıkış butonu ve uzun basınca
/// kombin silme vardır. Başkasının profilinde sadece kombinleri ve
/// "Takip et" butonu görünür.
class ProfileScreen extends StatefulWidget {
  final String? uid;
  final String? username;

  /// "Hadi kombin yükle!" butonu Yükle sekmesine geçmek için bunu çağırır.
  final VoidCallback? onGoUpload;
  const ProfileScreen({super.key, this.uid, this.username, this.onGoUpload});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _service = OutfitService();
  final _auth = AuthService();
  final _follow = FollowService();
  bool _savingPhoto = false;
  int _avatarVersion = 0; // fotoğraf değişince avatarı yeniden çizmek için

  Future<void> _toggleFollow(String uid) async {
    try {
      await _follow.toggle(uid);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Takip işlemi yapılamadı: $e')));
    }
  }

  Future<void> _changePhoto(String uid) async {
    // pickImage tıklamanın hemen içinde çağrılmalı (web'de dosya penceresi için).
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 400,
      maxHeight: 400,
      imageQuality: 70,
    );
    if (x == null) return;
    setState(() => _savingPhoto = true);
    try {
      final bytes = await x.readAsBytes();
      await _auth.setProfilePhoto(bytes);
      UserAvatar.forget(uid);
      if (mounted) setState(() => _avatarVersion++);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Profil fotoğrafı kaydedilemedi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!;
    final uid = widget.uid ?? me.uid;
    final isMe = uid == me.uid;
    final username = isMe
        ? (me.displayName ?? 'kullanici')
        : (widget.username ?? 'kullanici');

    return DefaultTabController(
      length: isMe ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isMe ? 'Profilim' : '@$username'),
          actions: [
            if (isMe)
              IconButton(
                tooltip: 'Çıkış yap',
                icon: const Icon(Icons.logout),
                onPressed: () => _auth.signOut(),
              ),
          ],
        ),
        body: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              decoration: AppDeco.card(r: 26),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: (!isMe || _savingPhoto)
                        ? null
                        : () => _changePhoto(uid),
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: AppColors.blushSoft,
                            shape: BoxShape.circle,
                          ),
                          child: UserAvatar(
                            key: ValueKey(_avatarVersion),
                            uid: uid,
                            name: username,
                            radius: 44,
                          ),
                        ),
                        if (isMe)
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: CircleAvatar(
                              radius: 14,
                              backgroundColor: AppColors.blushDark,
                              child: _savingPhoto
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.photo_camera,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '@$username',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  StreamBuilder<(int, int)>(
                    stream: _follow.counts(uid),
                    builder: (_, s) {
                      final (followers, following) = s.data ?? (0, 0);
                      Widget link(String text, bool showFollowers) => InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => openFollowList(
                          context,
                          uid,
                          username,
                          followers: showFollowers,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Text(
                            text,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.muted,
                              decoration: TextDecoration.underline,
                              decorationColor: AppColors.line,
                            ),
                          ),
                        ),
                      );
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          link('$followers takipçi', true),
                          const Text(
                            '·',
                            style: TextStyle(color: AppColors.muted),
                          ),
                          link('$following takip', false),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _Bio(uid: uid, isMe: isMe),
                  if (!isMe) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: StreamBuilder<bool>(
                            stream: _follow.isFollowing(uid),
                            builder: (_, s) => SizedBox(
                              width: double.infinity,
                              child: (s.data ?? false)
                                  ? OutlinedButton.icon(
                                      onPressed: () => _toggleFollow(uid),
                                      icon: const Icon(Icons.check),
                                      label: const Text('Takip ediliyor'),
                                    )
                                  : FilledButton.icon(
                                      onPressed: () => _toggleFollow(uid),
                                      icon: const Icon(Icons.person_add_alt_1),
                                      label: const Text('Takip et'),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () => openChat(context, uid, username),
                          icon: const Icon(Icons.chat_bubble_outline_rounded),
                          label: const Text('Mesaj'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            PillTabBar(
              tabs: [
                Tab(text: isMe ? 'Kombinlerim' : 'Kombinleri'),
                if (isMe) const Tab(text: 'Kaydedilenler'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  StreamBuilder<List<Outfit>>(
                    stream: _service.byOwner(uid),
                    builder: (_, s) {
                      if (s.hasError) return _error(s.error);
                      if (!s.hasData) return _loading();
                      if (s.data!.isEmpty) {
                        if (!isMe) return _empty('Henüz kombin paylaşmamış.');
                        return _empty(
                          'Burada bir şey yok. Hadi kombin yükle!',
                          button: widget.onGoUpload == null
                              ? null
                              : FilledButton.icon(
                                  onPressed: widget.onGoUpload,
                                  icon: const Icon(Icons.add_a_photo_outlined),
                                  label: const Text('Kombin yükle'),
                                ),
                        );
                      }
                      return _grid(s.data!, deletable: isMe);
                    },
                  ),
                  if (isMe)
                    StreamBuilder<List<String>>(
                      stream: _service.savedIds(),
                      builder: (_, s) {
                        if (s.hasError) return _error(s.error);
                        if (!s.hasData) return _loading();
                        return FutureBuilder<List<Outfit>>(
                          future: _service.getMany(s.data!),
                          builder: (_, f) {
                            if (f.hasError) return _error(f.error);
                            if (!f.hasData) return _loading();
                            if (f.data!.isEmpty) {
                              return _empty('Henüz kaydettiğin kombin yok.');
                            }
                            return _grid(f.data!);
                          },
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loading() => const Center(child: CircularProgressIndicator());

  Widget _error(Object? e) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        'Yüklenemedi: $e',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.redAccent),
      ),
    ),
  );

  Widget _empty(String text, {Widget? button}) => Center(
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
        const SizedBox(height: 8),
        Text(text, style: const TextStyle(color: AppColors.muted)),
        if (button != null) ...[const SizedBox(height: 12), button],
      ],
    ),
  );

  Widget _grid(List<Outfit> list, {bool deletable = false}) => GridView.builder(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      childAspectRatio: 0.56,
    ),
    itemCount: list.length,
    itemBuilder: (context, i) => OutfitCard(
      outfit: list[i],
      onLongPress: deletable
          ? () => confirmAndDeleteOutfit(context, list[i].id)
          : null,
    ),
  );
}

/// Profildeki biyografi. Kendi profilinde dokununca düzenlenir.
class _Bio extends StatelessWidget {
  final String uid;
  final bool isMe;
  const _Bio({required this.uid, required this.isMe});

  Future<void> _edit(BuildContext context, String current) async {
    final ctrl = TextEditingController(text: current);
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Biyografi'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          maxLength: AuthService.maxBioLength,
          decoration: const InputDecoration(
            hintText: 'Kendinden ve tarzından biraz bahset...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (text == null) return;
    try {
      await AuthService().setBio(text);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Biyografi kaydedilemedi: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: AuthService().profile(uid),
      builder: (context, s) {
        final bio = (s.data?['bio'] as String? ?? '').trim();
        if (!isMe) {
          if (bio.isEmpty) return const SizedBox.shrink();
          return Text(
            bio,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.35,
              color: AppColors.ink,
            ),
          );
        }
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _edit(context, bio),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.butterSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    bio.isEmpty ? 'Biyografi ekle' : bio,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: bio.isEmpty ? AppColors.muted : AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: AppColors.blushDark,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
