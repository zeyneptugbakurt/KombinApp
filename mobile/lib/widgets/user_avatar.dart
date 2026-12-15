import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Kullanıcının profil fotoğrafını (users/{uid}.photoBase64) yuvarlak gösterir.
/// Fotoğraf yoksa kullanıcı adının baş harfini gösterir.
/// Okunan fotoğraflar uygulama açıkken bellekte tutulur.
class UserAvatar extends StatelessWidget {
  final String uid;
  final String name;
  final double radius;
  const UserAvatar(
      {super.key, required this.uid, required this.name, this.radius = 14});

  static final Map<String, Uint8List?> _cache = {};

  /// Profil fotoğrafı değişince önbelleği temizlemek için.
  static void forget(String uid) => _cache.remove(uid);

  static Future<Uint8List?> _load(String uid) async {
    if (_cache.containsKey(uid)) return _cache[uid];
    final d =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final b64 = d.data()?['photoBase64'] as String?;
    final bytes = b64 == null ? null : base64Decode(b64);
    _cache[uid] = bytes;
    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    return FutureBuilder<Uint8List?>(
      future: _load(uid),
      builder: (_, snap) => CircleAvatar(
        radius: radius,
        backgroundColor: AppColors.blush.withValues(alpha: 0.5),
        backgroundImage: snap.data == null ? null : MemoryImage(snap.data!),
        child: snap.data == null
            ? Text(initial,
                style: TextStyle(
                    fontSize: radius * 0.9,
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600))
            : null,
      ),
    );
  }
}

/// Üst çubukta avatar + kullanıcı adı. Uzun adlar "..." ile kısalır,
/// yandaki butonların altına taşmaz.
class OwnerTitle extends StatelessWidget {
  final String name;
  final Widget avatar;
  final VoidCallback? onTap;
  const OwnerTitle({
    super.key,
    required this.name,
    required this.avatar,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        avatar,
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            '@$name',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16),
          ),
        ),
      ],
    ),
  );
}
