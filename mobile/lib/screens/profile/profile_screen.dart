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

/// Bir kullanıcının profilini yeni sayfada açar.
void openProfile(BuildContext context, String uid, String username) {
  Navigator.push(
    context,
    MaterialPageRoute(
        builder: (_) => ProfileScreen(uid: uid, username: username)),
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

  Future<void> _changePhoto(String uid) async {
    // pickImage tıklamanın hemen içinde çağrılmalı (web'de dosya penceresi için).
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 70);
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
            SnackBar(content: Text('Profil fotoğrafı kaydedilemedi: $e')));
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
          title: Text('@$username'),
          actions: [
            if (isMe)
              IconButton(
                  tooltip: 'Çıkış yap',
                  icon: const Icon(Icons.logout),
                  onPressed: () => _auth.signOut()),
          ],
        ),
        body: Column(children: [
          const SizedBox(height: 8),
          GestureDetector(
            onTap: (!isMe || _savingPhoto) ? null : () => _changePhoto(uid),
            child: Stack(alignment: Alignment.bottomRight, children: [
              UserAvatar(
                  key: ValueKey(_avatarVersion),
                  uid: uid,
                  name: username,
                  radius: 44),
              if (isMe)
                CircleAvatar(
                  radius: 14,
                  backgroundColor: AppColors.blushDark,
                  child: _savingPhoto
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.photo_camera,
                          size: 16, color: Colors.white),
                ),
            ]),
          ),
          const SizedBox(height: 6),
          StreamBuilder<(int, int)>(
            stream: _follow.counts(uid),
            builder: (_, s) {
              final (followers, following) = s.data ?? (0, 0);
              return Text('$followers takipçi · $following takip',
                  style: const TextStyle(color: AppColors.ink));
            },
          ),
          const SizedBox(height: 6),
          if (isMe)
            const Text('Fotoğrafı değiştirmek için dokun',
                style: TextStyle(fontSize: 12, color: AppColors.muted))
          else
            StreamBuilder<bool>(
              stream: _follow.isFollowing(uid),
              builder: (_, s) => (s.data ?? false)
                  ? OutlinedButton.icon(
                      onPressed: () => _follow.toggle(uid),
                      icon: const Icon(Icons.check),
                      label: const Text('Takip ediliyor'))
                  : FilledButton.icon(
                      onPressed: () => _follow.toggle(uid),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Takip et')),
            ),
          TabBar(
            indicatorColor: AppColors.blushDark,
            labelColor: AppColors.ink,
            tabs: [
              Tab(text: isMe ? 'Kombinlerim' : 'Kombinleri'),
              if (isMe) const Tab(text: 'Kaydedilenler'),
            ],
          ),
          Expanded(
            child: TabBarView(children: [
              StreamBuilder<List<Outfit>>(
                stream: _service.byOwner(uid),
                builder: (_, s) {
                  if (s.hasError) return _error(s.error);
                  if (!s.hasData) return _loading();
                  if (s.data!.isEmpty) {
                    if (!isMe) return _empty('Henüz kombin paylaşmamış.');
                    return _empty('Burada bir şey yok. Hadi kombin yükle!',
                        button: widget.onGoUpload == null
                            ? null
                            : FilledButton.icon(
                                onPressed: widget.onGoUpload,
                                icon: const Icon(Icons.add_a_photo_outlined),
                                label: const Text('Kombin yükle')));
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
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _loading() => const Center(child: CircularProgressIndicator());

  Widget _error(Object? e) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Yüklenemedi: $e',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.redAccent)),
        ),
      );

  Widget _empty(String text, {Widget? button}) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.checkroom_outlined,
              size: 48, color: AppColors.blushDark),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(color: AppColors.muted)),
          if (button != null) ...[const SizedBox(height: 12), button],
        ]),
      );

  Widget _grid(List<Outfit> list, {bool deletable = false}) =>
      GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.58),
        itemCount: list.length,
        itemBuilder: (context, i) => OutfitCard(
          outfit: list[i],
          onLongPress: deletable
              ? () => confirmAndDeleteOutfit(context, list[i].id)
              : null,
        ),
      );
}
