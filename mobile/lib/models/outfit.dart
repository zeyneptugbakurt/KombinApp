import 'package:cloud_firestore/cloud_firestore.dart';

/// Kombindeki tek bir parça (ör. "Beyaz gömlek - Zara").
/// [source] = 'user' kullanıcı girdi, 'ai' model buldu.
class OutfitItem {
  final String category; // ust, alt, ayakkabi, canta, aksesuar, dis_giyim, elbise
  final String name;
  final String? storeName;
  final String? link;
  final String source;
  final double? confidence; // sadece AI eşleşmelerinde (0-1)

  const OutfitItem({
    required this.category,
    required this.name,
    this.storeName,
    this.link,
    this.source = 'user',
    this.confidence,
  });

  factory OutfitItem.fromMap(Map<String, dynamic> m) => OutfitItem(
        category: m['category'] ?? 'diger',
        name: m['name'] ?? '',
        storeName: m['storeName'],
        link: m['link'],
        source: m['source'] ?? 'user',
        confidence: (m['confidence'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toMap() => {
        'category': category,
        'name': name,
        'storeName': storeName,
        'link': link,
        'source': source,
        'confidence': confidence,
      };
}

/// ML servisinin yazdığı analiz sonucu.
class AiAnalysis {
  final double score; // 0-5 genel puan
  final double colorHarmony; // 0-1
  final double trend; // 0-1
  final List<String> palette; // hex renkler
  final List<String> notes; // kullanıcıya açıklama

  const AiAnalysis({
    required this.score,
    required this.colorHarmony,
    required this.trend,
    required this.palette,
    required this.notes,
  });

  factory AiAnalysis.fromMap(Map<String, dynamic> m) => AiAnalysis(
        score: (m['score'] as num?)?.toDouble() ?? 0,
        colorHarmony: (m['colorHarmony'] as num?)?.toDouble() ?? 0,
        trend: (m['trend'] as num?)?.toDouble() ?? 0,
        palette: List<String>.from(m['palette'] ?? const []),
        notes: List<String>.from(m['notes'] ?? const []),
      );
}

class Outfit {
  final String id;
  final String ownerId;
  final String ownerName;
  final String? imageUrl; // eski/Storage sürümü için; artık null
  final String description;
  final List<String> tags;
  final List<OutfitItem> items;
  final double ratingSum;
  final int ratingCount;
  final int commentCount;
  final int saveCount;
  final AiAnalysis? ai;
  final DateTime? createdAt;

  const Outfit({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.imageUrl,
    required this.description,
    required this.tags,
    required this.items,
    this.ratingSum = 0,
    this.ratingCount = 0,
    this.commentCount = 0,
    this.saveCount = 0,
    this.ai,
    this.createdAt,
  });

  double get avgRating => ratingCount == 0 ? 0 : ratingSum / ratingCount;

  factory Outfit.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? {};
    return Outfit(
      id: doc.id,
      ownerId: m['ownerId'] ?? '',
      ownerName: m['ownerName'] ?? '',
      imageUrl: m['imageUrl'],
      description: m['description'] ?? '',
      tags: List<String>.from(m['tags'] ?? const []),
      items: (m['items'] as List? ?? const [])
          .map((e) => OutfitItem.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      ratingSum: (m['ratingSum'] as num?)?.toDouble() ?? 0,
      ratingCount: (m['ratingCount'] as num?)?.toInt() ?? 0,
      commentCount: (m['commentCount'] as num?)?.toInt() ?? 0,
      saveCount: (m['saveCount'] as num?)?.toInt() ?? 0,
      ai: m['ai'] == null ? null : AiAnalysis.fromMap(Map<String, dynamic>.from(m['ai'])),
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
