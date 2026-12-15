import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/outfit.dart';
import '../models/social.dart';
import 'notification_service.dart';

/// Kombin, puan, yorum, kaydetme ve koleksiyon işlemleri.
class OutfitService {
  final _db = FirebaseFirestore.instance;

  /// Fotoğraflar ücretsiz planda kalmak için Storage yerine Firestore'da,
  /// ayrı bir koleksiyonda (outfit_images/{outfitId}) base64 olarak tutulur.
  /// Ayrı koleksiyon olması akışı hafif tutar: kombin listesi resimsiz gelir,
  /// her kart kendi resmini ayrıca (ve önbellekten) okur.
  static const maxImageBytes = 700 * 1024; // Firestore belge sınırı 1 MiB
  static final Map<String, Uint8List> _imageCache = {};

  User get _me => FirebaseAuth.instance.currentUser!;
  CollectionReference<Map<String, dynamic>> get _outfits =>
      _db.collection('outfits');

  // ---------------- AKIŞ (Ana sayfa) ----------------

  /// Basit akış: en yeni kombinler. İleride "takip edilen etiketler" veya
  /// AI puanına göre sıralama eklenebilir.
  Stream<List<Outfit>> feed({int limit = 30}) => _outfits
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(Outfit.fromDoc).toList());

  Stream<Outfit> watch(String outfitId) =>
      // Silinmiş kombinde boş veri göstermemek için var olmayanı atla.
      _outfits
          .doc(outfitId)
          .snapshots()
          .where((d) => d.exists)
          .map(Outfit.fromDoc);

  /// Bileşik indeks gerektirmesin diye sıralama uygulama içinde yapılır.
  Stream<List<Outfit>> byOwner(String uid) =>
      _outfits.where('ownerId', isEqualTo: uid).snapshots().map((s) {
        final list = s.docs.map(Outfit.fromDoc).toList();
        list.sort(
          (a, b) => (b.createdAt ?? DateTime(2100)).compareTo(
            a.createdAt ?? DateTime(2100),
          ),
        );
        return list;
      });

  /// Takip edilen kullanıcıların kombinleri. Firestore whereIn en fazla 30
  /// değer aldığı için liste 30'luk parçalara bölünür, her parça canlı
  /// dinlenir ve sonuçlar birleştirilir. İndeks gerektirmesin diye sıralama
  /// uygulamada yapılır.
  Stream<List<Outfit>> byOwners(List<String> uids) {
    if (uids.isEmpty) return Stream.value(const []);
    final chunks = <List<String>>[
      for (var i = 0; i < uids.length; i += 30)
        uids.sublist(i, i + 30 > uids.length ? uids.length : i + 30),
    ];
    final parts = List<List<Outfit>?>.filled(chunks.length, null);
    final subs = <StreamSubscription>[];
    late final StreamController<List<Outfit>> ctrl;
    ctrl = StreamController<List<Outfit>>(
      onListen: () {
        for (var i = 0; i < chunks.length; i++) {
          subs.add(
            _outfits.where('ownerId', whereIn: chunks[i]).snapshots().listen((
              s,
            ) {
              parts[i] = s.docs.map(Outfit.fromDoc).toList();
              if (parts.every((p) => p != null)) {
                final all = [for (final p in parts) ...p!];
                all.sort(
                  (a, b) => (b.createdAt ?? DateTime(2100)).compareTo(
                    a.createdAt ?? DateTime(2100),
                  ),
                );
                ctrl.add(all);
              }
            }, onError: ctrl.addError),
          );
        }
      },
      onCancel: () {
        for (final s in subs) {
          s.cancel();
        }
      },
    );
    return ctrl.stream;
  }

  // ---------------- SİLME ----------------

  /// Kombini siler (sadece sahibi): kombin, fotoğrafı, puanları, yorumları
  /// ve kullanıcının kendi koleksiyonlarındaki kaydı. Başkalarının
  /// kaydettikleri kalabilir; uygulama bulunamayan kombinleri atlar.
  Future<void> deleteOutfit(String outfitId) async {
    final ref = _outfits.doc(outfitId);
    final refs = <DocumentReference>[
      for (final d in (await ref.collection('ratings').get()).docs) d.reference,
      for (final d in (await ref.collection('comments').get()).docs)
        d.reference,
    ];
    final cols = await _collections
        .where('outfitIds', arrayContains: outfitId)
        .get();
    // Batch en fazla 500 işlem alır.
    for (var i = 0; i < refs.length; i += 450) {
      final b = _db.batch();
      for (final r in refs.skip(i).take(450)) {
        b.delete(r);
      }
      await b.commit();
    }
    final batch = _db.batch();
    for (final c in cols.docs) {
      batch.update(c.reference, {
        'outfitIds': FieldValue.arrayRemove([outfitId]),
      });
    }
    batch.delete(_db.collection('outfit_images').doc(outfitId));
    batch.delete(ref);
    await batch.commit();
    _imageCache.remove(outfitId);
  }

  // ---------------- YÜKLEME ----------------

  /// Fotoğrafı Firestore'a (outfit_images) ve kombini outfits'e yazar, id döner.
  Future<String> createOutfit({
    required Uint8List imageBytes,
    required String description,
    required List<String> tags,
    required List<OutfitItem> items,
  }) async {
    if (imageBytes.lengthInBytes > maxImageBytes) {
      throw Exception('Fotoğraf çok büyük, daha küçük bir fotoğraf seç.');
    }
    final doc = _outfits.doc();
    final batch = _db.batch();
    batch.set(_db.collection('outfit_images').doc(doc.id), {
      'ownerId': _me.uid,
      'data': base64Encode(imageBytes),
    });
    batch.set(doc, {
      'ownerId': _me.uid,
      'ownerName': _me.displayName ?? 'Kullanıcı',
      'imageUrl':
          null, // Storage kullanılmıyor; resim outfit_images/{id} içinde
      'description': description,
      'tags': tags,
      'items': items.map((e) => e.toMap()).toList(),
      'ratingSum': 0,
      'ratingCount': 0,
      'commentCount': 0,
      'saveCount': 0,
      'ai': null,
      'aiStatus': 'pending', // ML servisi 'done' veya 'error' yapar
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    _imageCache[doc.id] = imageBytes;
    return doc.id;
  }

  /// Kombinin fotoğrafını okur (uygulama açıkken bellekte önbelleğe alınır).
  Future<Uint8List?> imageBytes(String outfitId) async {
    final cached = _imageCache[outfitId];
    if (cached != null) return cached;
    final d = await _db.collection('outfit_images').doc(outfitId).get();
    final data = d.data()?['data'] as String?;
    if (data == null) return null;
    final bytes = base64Decode(data);
    _imageCache[outfitId] = bytes;
    return bytes;
  }

  // ---------------- PUANLAMA (0.5 adımlı, 0.5 - 5) ----------------

  Future<double?> myRating(String outfitId) async {
    final d = await _outfits
        .doc(outfitId)
        .collection('ratings')
        .doc(_me.uid)
        .get();
    return (d.data()?['value'] as num?)?.toDouble();
  }

  /// Transaction: kullanıcı daha önce puan verdiyse farkı ekler,
  /// böylece ortalama her zaman doğru kalır.
  Future<void> rate(String outfitId, double value) async {
    assert(value >= 0.5 && value <= 5 && (value * 2) % 1 == 0);
    final outfitRef = _outfits.doc(outfitId);
    final ratingRef = outfitRef.collection('ratings').doc(_me.uid);

    final first = await _db.runTransaction((tx) async {
      final old = await tx.get(ratingRef);
      final oldValue = (old.data()?['value'] as num?)?.toDouble();
      tx.set(ratingRef, {
        'value': value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (oldValue == null) {
        tx.update(outfitRef, {
          'ratingSum': FieldValue.increment(value),
          'ratingCount': FieldValue.increment(1),
        });
      } else {
        tx.update(outfitRef, {
          'ratingSum': FieldValue.increment(value - oldValue),
        });
      }
      return oldValue == null;
    });
    // Sadece ilk puanda kombin sahibine bildirim.
    if (first) {
      unawaited(
        _notifyOwner(
          outfitId,
          type: NotificationType.rating,
          text: value.toStringAsFixed(1).replaceAll('.', ','),
        ),
      );
    }
  }

  /// Kombin sahibine (ve yanıtlarda [replyToUid] kişisine) bildirim gönderir.
  /// Asıl işlem bittikten sonra çağrılır; hata olursa sessizce geçilir.
  Future<void> _notifyOwner(
    String outfitId, {
    required String type,
    required String text,
    String? replyToUid,
  }) async {
    try {
      final outfit = await _outfits.doc(outfitId).get();
      // Yanıt verilen kişi kombin sahibiyse tek bildirim (yanıt) gider.
      final targets = <String, String>{
        (outfit.data()?['ownerId'] as String?) ?? '': type,
        ?replyToUid: NotificationType.reply,
      };
      final notes = NotificationService();
      targets.forEach(
        (uid, t) =>
            notes.send(toUid: uid, type: t, outfitId: outfitId, text: text),
      );
    } catch (_) {
      // Bildirim gitmese de puan / yorum kaydedildi.
    }
  }

  // ---------------- YORUMLAR ----------------

  Stream<List<OutfitComment>> comments(String outfitId) => _outfits
      .doc(outfitId)
      .collection('comments')
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map(OutfitComment.fromDoc).toList());

  /// [parentId] verilirse yorum, o yoruma yanıt olarak kaydedilir.
  /// [replyToUid] yanıt verilen kişidir; ona ve kombin sahibine bildirim gider.
  Future<void> addComment(
    String outfitId,
    String text, {
    String? parentId,
    String? replyToUid,
  }) async {
    final outfitRef = _outfits.doc(outfitId);
    final batch = _db.batch();
    batch.set(outfitRef.collection('comments').doc(), {
      'userId': _me.uid,
      'userName': _me.displayName ?? 'Kullanıcı',
      'text': text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'parentId': parentId,
      'likedBy': <String>[],
    });
    batch.update(outfitRef, {'commentCount': FieldValue.increment(1)});
    await batch.commit();
    unawaited(
      _notifyOwner(
        outfitId,
        type: NotificationType.comment,
        text: text.trim(),
        replyToUid: replyToUid,
      ),
    );
  }

  /// Yorumu beğen / beğeniyi geri al.
  Future<void> toggleCommentLike(String outfitId, OutfitComment comment) async {
    final liked = comment.likedBy.contains(_me.uid);
    await _outfits.doc(outfitId).collection('comments').doc(comment.id).update({
      'likedBy': liked
          ? FieldValue.arrayRemove([_me.uid])
          : FieldValue.arrayUnion([_me.uid]),
    });
    if (!liked) {
      NotificationService().send(
        toUid: comment.userId,
        type: NotificationType.like,
        outfitId: outfitId,
        text: comment.text,
      );
    }
  }

  // ---------------- KAYDETME ----------------

  DocumentReference<Map<String, dynamic>> _savedRef(String outfitId) =>
      _db.collection('users').doc(_me.uid).collection('saved').doc(outfitId);

  Stream<bool> isSaved(String outfitId) =>
      _savedRef(outfitId).snapshots().map((d) => d.exists);

  Future<void> toggleSave(String outfitId) async {
    final ref = _savedRef(outfitId);
    final outfitRef = _outfits.doc(outfitId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.exists) {
        tx.delete(ref);
        tx.update(outfitRef, {'saveCount': FieldValue.increment(-1)});
      } else {
        tx.set(ref, {'savedAt': FieldValue.serverTimestamp()});
        tx.update(outfitRef, {'saveCount': FieldValue.increment(1)});
      }
    });
  }

  Stream<List<String>> savedIds() => _db
      .collection('users')
      .doc(_me.uid)
      .collection('saved')
      .orderBy('savedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => d.id).toList());

  Future<List<Outfit>> getMany(List<String> ids) async {
    if (ids.isEmpty) return [];
    final result = <Outfit>[];
    // Firestore whereIn en fazla 30 değer alır -> parçalara böl.
    for (var i = 0; i < ids.length; i += 30) {
      final chunk = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
      final s = await _outfits
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      result.addAll(s.docs.where((d) => d.exists).map(Outfit.fromDoc));
    }
    return result;
  }

  // ---------------- KOLEKSİYONLAR ----------------

  CollectionReference<Map<String, dynamic>> get _collections =>
      _db.collection('users').doc(_me.uid).collection('collections');

  Stream<List<OutfitCollection>> myCollections() => _collections
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(OutfitCollection.fromDoc).toList());

  Future<void> createCollection(String name) => _collections.add({
    'name': name.trim(),
    'outfitIds': <String>[],
    'coverOutfitId': null,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<void> addToCollection(String collectionId, Outfit outfit) =>
      _collections.doc(collectionId).update({
        'outfitIds': FieldValue.arrayUnion([outfit.id]),
        'coverOutfitId': outfit.id,
      });

  Future<void> removeFromCollection(String collectionId, String outfitId) =>
      _collections.doc(collectionId).update({
        'outfitIds': FieldValue.arrayRemove([outfitId]),
      });

  Future<void> deleteCollection(String collectionId) =>
      _collections.doc(collectionId).delete();
}
