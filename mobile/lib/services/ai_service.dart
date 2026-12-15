import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

/// Python FastAPI ML servisini çağırır.
/// Servis sonucu doğrudan Firestore'daki kombine yazar (outfits/{id}.ai),
/// uygulama da kombini dinlediği için sonuç ekrana kendiliğinden düşer.
class AiService {
  /// Geliştirmede:
  ///  - Android emülatör: http://10.0.2.2:8000
  ///  - iOS simülatör / masaüstü: http://localhost:8000
  ///  - Gerçek telefon: bilgisayarın yerel IP'si, ör. http://192.168.1.20:8000
  /// Web için ayar gerekmez: servis, sayfanın açıldığı bilgisayarda aranır.
  /// (Mac'te localhost:5050 açılırsa localhost:8000, telefondan
  /// 192.168.1.3:5050 açılırsa 192.168.1.3:8000.)
  /// Diğerlerinde: flutter run --dart-define=ML_API=http://10.0.2.2:8000
  static const _override = String.fromEnvironment('ML_API');
  static String get baseUrl => _override.isNotEmpty
      ? _override
      : (kIsWeb ? 'http://${Uri.base.host}:8000' : 'http://10.0.2.2:8000');

  Future<void> requestAnalysis(String outfitId) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final res = await http.post(
      Uri.parse('$baseUrl/analyze'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'outfit_id': outfitId}),
    );
    if (res.statusCode >= 400) {
      throw Exception('AI analizi başarısız: ${res.statusCode} ${res.body}');
    }
  }
}
