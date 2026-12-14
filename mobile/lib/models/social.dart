import 'package:cloud_firestore/cloud_firestore.dart';

class OutfitComment {
  final String id;
  final String userId;
  final String userName;
  final String text;
  final DateTime? createdAt;

  /// Yanıtsa, yanıt verilen (üst) yorumun id'si; ana yorumda null.
  final String? parentId;

  /// Yorumu beğenen kullanıcıların uid listesi.
  final List<String> likedBy;

  const OutfitComment({
    required this.id,
    required this.userId,
    required this.userName,
    required this.text,
    this.createdAt,
    this.parentId,
    this.likedBy = const [],
  });

  factory OutfitComment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? {};
    return OutfitComment(
      id: doc.id,
      userId: m['userId'] ?? '',
      userName: m['userName'] ?? '',
      text: m['text'] ?? '',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
      parentId: m['parentId'] as String?,
      likedBy: List<String>.from(m['likedBy'] ?? const []),
    );
  }
}

/// Kullanıcının kombinlerini kategorize ettiği koleksiyon (ör. "Okul", "Düğün").
class OutfitCollection {
  final String id;
  final String name;
  final List<String> outfitIds;
  final String? coverOutfitId; // kapak resmi bu kombinin resmi

  const OutfitCollection({
    required this.id,
    required this.name,
    required this.outfitIds,
    this.coverOutfitId,
  });

  factory OutfitCollection.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? {};
    return OutfitCollection(
      id: doc.id,
      name: m['name'] ?? '',
      outfitIds: List<String>.from(m['outfitIds'] ?? const []),
      coverOutfitId: m['coverOutfitId'],
    );
  }
}
