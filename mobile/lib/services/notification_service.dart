import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Bildirim türleri.
class NotificationType {
  static const follow = 'follow'; // seni takip etti
  static const comment = 'comment'; // kombinine yorum yaptı
  static const reply = 'reply'; // yorumuna yanıt verdi
  static const rating = 'rating'; // kombinine puan verdi
  static const like = 'like'; // yorumunu beğendi
}

/// Bildirim kutusundaki tek bir kayıt.
///   users/{alıcı}/notifications/{id}
///   type, fromUid, fromName, outfitId?, text, read, createdAt
class AppNotification {
  final String id;
  final String type;
  final String fromUid;
  final String fromName;
  final String? outfitId;
  final String text;
  final bool read;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.fromUid,
    required this.fromName,
    this.outfitId,
    this.text = '',
    this.read = false,
    this.createdAt,
  });

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? {};
    return AppNotification(
      id: doc.id,
      type: m['type'] ?? '',
      fromUid: m['fromUid'] ?? '',
      fromName: m['fromName'] ?? 'kullanici',
      outfitId: m['outfitId'] as String?,
      text: m['text'] ?? '',
      read: m['read'] == true,
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Ekranda gösterilecek cümle (kullanıcı adı hariç).
  String get message {
    final kisa = text.length > 60 ? '${text.substring(0, 60)}...' : text;
    switch (type) {
      case NotificationType.follow:
        return 'seni takip etmeye başladı.';
      case NotificationType.comment:
        return 'kombinine yorum yaptı: $kisa';
      case NotificationType.reply:
        return 'yorumuna yanıt verdi: $kisa';
      case NotificationType.rating:
        return 'kombinine $kisa puan verdi.';
      case NotificationType.like:
        return 'yorumunu beğendi: $kisa';
      default:
        return kisa;
    }
  }
}

class NotificationService {
  final _db = FirebaseFirestore.instance;
  User get _me => FirebaseAuth.instance.currentUser!;

  CollectionReference<Map<String, dynamic>> _box(String uid) =>
      _db.collection('users').doc(uid).collection('notifications');

  /// Yazılacak bildirimin yeri ve içeriği. Kişi kendine bildirim göndermez: [toUid] ben isem null.
  (DocumentReference<Map<String, dynamic>>, Map<String, dynamic>)? build({
    required String toUid,
    required String type,
    String? outfitId,
    String text = '',
  }) {
    if (toUid.isEmpty || toUid == _me.uid) return null;
    return (
      _box(toUid).doc(),
      {
        'type': type,
        'fromUid': _me.uid,
        'fromName': _me.displayName ?? 'kullanici',
        'outfitId': outfitId,
        'text': text,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
  }

  /// Bildirimi gönderir ve beklemez. Takip, yorum, puan gibi asıl işlemler
  /// tamamlandıktan sonra ayrıca çağrılır; bildirim yazılamazsa asıl işlem
  /// bundan etkilenmez.
  void send({
    required String toUid,
    required String type,
    String? outfitId,
    String text = '',
  }) {
    final n = build(toUid: toUid, type: type, outfitId: outfitId, text: text);
    if (n == null) return;
    n.$1.set(n.$2).catchError((Object _) {});
  }

  /// Bildirimlerim, en yenisi üstte.
  Stream<List<AppNotification>> mine({int limit = 50}) =>
      _box(_me.uid)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .snapshots()
          .map((s) => s.docs.map(AppNotification.fromDoc).toList());

  /// Okunmamış bildirim sayısı (zil üstündeki rozet).
  Stream<int> unreadCount() =>
      _box(_me.uid)
          .where('read', isEqualTo: false)
          .snapshots()
          .map((s) => s.size);

  Future<void> markAllRead() async {
    final s = await _box(_me.uid).where('read', isEqualTo: false).get();
    if (s.docs.isEmpty) return;
    final batch = _db.batch();
    for (final d in s.docs) {
      batch.update(d.reference, {'read': true});
    }
    await batch.commit();
  }
}
