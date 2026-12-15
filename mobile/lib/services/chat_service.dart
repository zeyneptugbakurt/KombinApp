import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// İki kişilik sohbet (ör. arkadaşa kombin gönderme, özelden link sorma).
///
/// Firestore yapısı:
///   chats/{chatId}                 members, memberNames, lastText, updatedAt
///   chats/{chatId}/messages/{id}   senderId, text, outfitId?, createdAt
/// chatId = iki uid'nin alfabetik sırayla "_" ile birleşimi; böylece iki kişi
/// arasında her zaman tek sohbet olur.
class Chat {
  final String id;
  final List<String> members;
  final Map<String, String> memberNames;
  final String lastText;
  final DateTime? updatedAt;

  /// Bu sohbette okunmamış mesajı olan kişiler.
  final List<String> unreadBy;

  const Chat({
    required this.id,
    required this.members,
    required this.memberNames,
    required this.lastText,
    this.updatedAt,
    this.unreadBy = const [],
  });

  bool unreadFor(String uid) => unreadBy.contains(uid);

  /// Sohbetteki diğer kişinin uid'si.
  String otherId(String me) =>
      members.firstWhere((m) => m != me, orElse: () => me);
  String otherName(String me) => memberNames[otherId(me)] ?? 'kullanici';

  factory Chat.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? {};
    return Chat(
      id: doc.id,
      members: List<String>.from(m['members'] ?? const []),
      memberNames: Map<String, String>.from(m['memberNames'] ?? const {}),
      lastText: m['lastText'] ?? '',
      updatedAt: (m['updatedAt'] as Timestamp?)?.toDate(),
      unreadBy: List<String>.from(m['unreadBy'] ?? const []),
    );
  }
}

class ChatMessage {
  final String id;
  final String senderId;
  final String text;
  final String? outfitId; // kombin gönderildiyse
  final DateTime? createdAt;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.outfitId,
    this.createdAt,
  });

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? {};
    return ChatMessage(
      id: doc.id,
      senderId: m['senderId'] ?? '',
      text: m['text'] ?? '',
      outfitId: m['outfitId'] as String?,
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ChatService {
  final _db = FirebaseFirestore.instance;
  User get _me => FirebaseAuth.instance.currentUser!;
  String get myUid => _me.uid;

  CollectionReference<Map<String, dynamic>> get _chats =>
      _db.collection('chats');

  static String chatIdFor(String a, String b) {
    final ids = [a, b]..sort();
    return ids.join('_');
  }

  /// Sohbetlerim, en yeni mesaj üstte. Bileşik indeks gerektirmesin diye
  /// sıralama uygulamada yapılır.
  Stream<List<Chat>> myChats() =>
      _chats.where('members', arrayContains: _me.uid).snapshots().map((s) {
        final list = s.docs.map(Chat.fromDoc).toList();
        list.sort(
          (a, b) => (b.updatedAt ?? DateTime(2100)).compareTo(
            a.updatedAt ?? DateTime(2100),
          ),
        );
        return list;
      });

  Stream<List<ChatMessage>> messages(String chatId) => _chats
      .doc(chatId)
      .collection('messages')
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map(ChatMessage.fromDoc).toList());

  /// Okunmamış mesajı olan sohbet sayısı = kaç kişiden mesaj geldiği.
  Stream<int> unreadChatCount() =>
      myChats().map((l) => l.where((c) => c.unreadFor(myUid)).length);

  /// Bu sohbette bana okunmamış mesaj var mı?
  Stream<bool> hasUnread(String chatId) => _chats
      .doc(chatId)
      .snapshots()
      .map(
        (d) =>
            List<String>.from(d.data()?['unreadBy'] ?? const [])
                .contains(myUid),
      );

  /// Sohbeti açınca okundu say.
  Future<void> markRead(String chatId) async {
    try {
      await _chats.doc(chatId).update({
        'unreadBy': FieldValue.arrayRemove([myUid]),
      });
    } catch (_) {
      // Sohbet henüz oluşmamış olabilir.
    }
  }

  /// [otherUid] kişisine mesaj gönderir; sohbet yoksa oluşturur.
  Future<void> send({
    required String otherUid,
    required String otherName,
    String text = '',
    String? outfitId,
  }) async {
    final body = text.trim();
    if (body.isEmpty && outfitId == null) return;
    final me = _me;
    final myName = me.displayName ?? 'kullanici';
    final chatRef = _chats.doc(chatIdFor(me.uid, otherUid));
    final now = FieldValue.serverTimestamp();
    final batch = _db.batch();
    batch.set(chatRef, {
      'members': [me.uid, otherUid],
      'memberNames': {me.uid: myName, otherUid: otherName},
      'lastText': body.isNotEmpty ? body : 'Bir kombin gönderdi',
      'updatedAt': now,
      'unreadBy': FieldValue.arrayUnion([otherUid]),
    }, SetOptions(merge: true));
    batch.set(chatRef.collection('messages').doc(), {
      'senderId': me.uid,
      'text': body,
      'outfitId': outfitId,
      'createdAt': now,
    });
    await batch.commit();
  }

  /// Kombin gönderirken seçilebilecek kişiler: takip ettiklerim ve
  /// mesajlaştıklarım. (uid, kullanıcı adı) listesi döner.
  Future<List<(String, String)>> contacts() async {
    final result = <String, String>{};
    // Okumalar sırayla değil aynı anda yapılır, liste daha çabuk açılır.
    final [chats, following] = await Future.wait([
      _chats.where('members', arrayContains: _me.uid).get(),
      _db.collection('users').doc(_me.uid).collection('following').get(),
    ]);
    for (final d in chats.docs) {
      final c = Chat.fromDoc(d);
      result[c.otherId(_me.uid)] = c.otherName(_me.uid);
    }
    final users = await Future.wait([
      for (final d in following.docs)
        if (!result.containsKey(d.id)) _db.collection('users').doc(d.id).get(),
    ]);
    for (final u in users) {
      result[u.id] = (u.data()?['username'] as String?) ?? 'kullanici';
    }
    result.remove(_me.uid);
    final list = result.entries.map((e) => (e.key, e.value)).toList();
    list.sort((a, b) => a.$2.compareTo(b.$2));
    return list;
  }
}
