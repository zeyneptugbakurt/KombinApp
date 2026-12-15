import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kombin/models/outfit.dart';
import 'package:kombin/services/auth_service.dart';
import 'package:kombin/services/chat_service.dart';
import 'package:kombin/services/notification_service.dart';
import 'package:kombin/theme/app_theme.dart';
import 'package:kombin/widgets/delete_outfit.dart';
import 'package:kombin/widgets/half_star_rating.dart';
import 'package:kombin/widgets/user_avatar.dart';

void main() {
  group('Puanlama', () {
    testWidgets('3.5 puan 3 dolu, 1 yarım, 1 boş yıldız gösterir', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: HalfStarRating(value: 3.5))),
      );
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
      expect(find.byIcon(Icons.star_half_rounded), findsOneWidget);
      expect(find.byIcon(Icons.star_outline_rounded), findsOneWidget);
    });

    testWidgets('yıldızın sol yarısı buçuklu, sağ yarısı tam puan verir', (
      tester,
    ) async {
      final verilen = <double>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: HalfStarRating(value: 0, size: 40, onChanged: verilen.add),
            ),
          ),
        ),
      );
      final ucuncu = tester.getTopLeft(find.byType(GestureDetector).at(2));
      await tester.tapAt(ucuncu + const Offset(10, 20));
      await tester.tapAt(ucuncu + const Offset(30, 20));
      expect(verilen, [2.5, 3.0]);
    });

    test('ortalama puan oy yoksa 0, varsa toplam / sayı', () {
      Outfit o(double sum, int count) => Outfit(
        id: 'x',
        ownerId: 'u',
        ownerName: 'zeynep',
        imageUrl: null,
        description: '',
        tags: const [],
        items: const [],
        ratingSum: sum,
        ratingCount: count,
      );
      expect(o(0, 0).avgRating, 0);
      expect(o(13.5, 3).avgRating, 4.5);
    });
  });

  group('Veri modeli', () {
    test('parça bilgisi kaydedilip geri okunduğunda aynı kalır', () {
      const parca = OutfitItem(
        category: 'alt',
        name: 'Geniş paça kot',
        storeName: 'Zara',
        link: 'https://www.zara.com',
      );
      final geri = OutfitItem.fromMap(parca.toMap());
      expect(geri.category, 'alt');
      expect(geri.name, 'Geniş paça kot');
      expect(geri.storeName, 'Zara');
      expect(geri.link, 'https://www.zara.com');
      expect(geri.source, 'user');
    });

    test('eksik analiz alanları varsayılan değerlerle okunur', () {
      final a = AiAnalysis.fromMap({'score': 4});
      expect(a.score, 4.0);
      expect(a.colorHarmony, 0);
      expect(a.palette, isEmpty);
      expect(a.notes, isEmpty);
    });
  });

  group('Hesap ve mesajlaşma', () {
    test('kullanıcı adı kuralı', () {
      final p = AuthService.usernamePattern;
      expect(p.hasMatch('zeynep_24'), isTrue);
      expect(p.hasMatch('ze'), isFalse); // çok kısa
      expect(p.hasMatch('Zeynep'), isFalse); // büyük harf
      expect(p.hasMatch('zeynep kurt'), isFalse); // boşluk
    });

    test('kullanıcı adı e-posta biçimine çevrilir', () {
      expect(AuthService.emailFor('ruya'), 'ruya@kombin.app');
    });

    test('bildirim cümleleri türüne göre oluşur', () {
      const takip = AppNotification(
        id: '1',
        type: NotificationType.follow,
        fromUid: 'u',
        fromName: 'elif',
      );
      const puan = AppNotification(
        id: '2',
        type: NotificationType.rating,
        fromUid: 'u',
        fromName: 'elif',
        text: '4,5',
      );
      expect(takip.message, 'seni takip etmeye başladı.');
      expect(puan.message, 'kombinine 4,5 puan verdi.');
    });

    test('iki kişi arasındaki sohbet kimliği sıradan bağımsızdır', () {
      expect(ChatService.chatIdFor('b', 'a'), ChatService.chatIdFor('a', 'b'));
      expect(ChatService.chatIdFor('a', 'b'), 'a_b');
    });
  });

  group('Arayüz', () {
    testWidgets('uzun kullanıcı adı silme butonuyla çakışmaz', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      IconButton buton(IconData i) => IconButton(
        visualDensity: VisualDensity.compact,
        icon: Icon(i),
        onPressed: () {},
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            appBar: AppBar(
              leading: const BackButton(),
              centerTitle: false,
              titleSpacing: 0,
              title: const OwnerTitle(
                name: 'cok_uzun_bir_kullanici_adi_burada',
                avatar: CircleAvatar(radius: 16),
              ),
              actions: [
                buton(Icons.delete_outline),
                buton(Icons.bookmark_border),
                buton(Icons.share_outlined),
                buton(Icons.create_new_folder_outlined),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final ad = tester.getRect(find.textContaining('@cok_uzun'));
      final sil = tester.getRect(
        find.widgetWithIcon(IconButton, Icons.delete_outline),
      );
      expect(ad.right, lessThanOrEqualTo(sil.left));
      expect(ad.width, greaterThan(80));
    });

    testWidgets('silme uyarısının butonu tema rengini kullanır', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => confirmAndDeleteOutfit(context, 'x'),
              child: const Text('aç'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      final zemin = tester.widget<Material>(
        find.descendant(
          of: find.widgetWithText(FilledButton, 'Sil'),
          matching: find.byType(Material),
        ),
      );
      expect(zemin.color, AppColors.blushDark);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
