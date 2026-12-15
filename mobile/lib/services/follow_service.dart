import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'notification_service.dart';

/// Profil takip etme.
/// users/{ben}/following/{o} ve users/{o}/followers/{ben} belgeleri ile
/// iki kullanıcıdaki followingCount / followerCount sayaçları tek batch'te
/// güncellenir, böylece hepsi tutarlı kalır.
class FollowService {
  final _db = FirebaseFirestore.instance;
  String get _me => FirebaseAuth.instance.currentUser!.uid;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _following(String uid) =>
      _user(uid).collection('following');
  CollectionReference<Map<String, dynamic>> _followers(String uid) =>
      _user(uid).collection('followers');

  Stream<bool> isFollowing(String uid) =>
      _following(_me).doc(uid).snapshots().map((d) => d.exists);

  Future<void> toggle(String uid) async {
    if (uid == _me) return; // kendini takip edemezsin
    final mine = _following(_me).doc(uid);
    final theirs = _followers(uid).doc(_me);
    final following = (await mine.get()).exists;
    final step = FieldValue.increment(following ? -1 : 1);
    final batch = _db.batch();
    if (following) {
      batch.delete(mine);
      batch.delete(theirs);
    } else {
      final now = FieldValue.serverTimestamp();
      batch.set(mine, {'createdAt': now});
      batch.set(theirs, {'createdAt': now});
    }
    batch.set(_user(_me), {'followingCount': step}, SetOptions(merge: true));
    batch.set(_user(uid), {'followerCount': step}, SetOptions(merge: true));
    await batch.commit();
    if (!following) {
      NotificationService().send(toUid: uid, type: NotificationType.follow);
    }
  }

  /// Benim takip ettiğim kullanıcıların id listesi (akıştaki Takip sekmesi).
  Stream<List<String>> myFollowingIds() =>
      _following(_me).snapshots().map((s) => s.docs.map((d) => d.id).toList());

  /// [uid] kullanıcısının takipçileri ([followers] true) ya da takip
  /// ettikleri: (uid, kullanıcı adı) listesi.
  Stream<List<(String, String)>> people(
    String uid, {
    required bool followers,
  }) => (followers ? _followers(uid) : _following(uid)).snapshots().asyncMap((
    s,
  ) async {
    final users = await Future.wait(s.docs.map((d) => _user(d.id).get()));
    final list = [
      for (final u in users)
        (u.id, (u.data()?['username'] as String?) ?? 'kullanici'),
    ];
    list.sort((a, b) => a.$2.compareTo(b.$2));
    return list;
  });

  /// (takipçi, takip) sayıları.
  Stream<(int, int)> counts(String uid) => _user(uid).snapshots().map((d) {
    final m = d.data() ?? const {};
    return (
      (m['followerCount'] as num? ?? 0).toInt(),
      (m['followingCount'] as num? ?? 0).toInt(),
    );
  });
}
