import 'package:material_ui/material_ui.dart';

import '../../models/outfit.dart';
import '../../services/outfit_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/outfit_card.dart';

/// Kaydedilen kombinler (alt menüdeki "Kaydedilen" sekmesi).
/// Profildeki "Kaydedilenler" sekmesiyle aynı veriyi gösterir.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = OutfitService();
    return Scaffold(
      appBar: AppBar(title: const Text('Kaydedilenler')),
      body: StreamBuilder<List<String>>(
        stream: service.savedIds(),
        builder: (_, s) {
          if (s.hasError) return _msg('Yüklenemedi: ${s.error}');
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return FutureBuilder<List<Outfit>>(
            future: service.getMany(s.data!),
            builder: (_, f) {
              if (f.hasError) return _msg('Yüklenemedi: ${f.error}');
              if (!f.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (f.data!.isEmpty) {
                return _msg(
                    'Henüz kaydettiğin kombin yok.\nBeğendiğin kombinlerde yer imine dokun.',
                    icon: Icons.bookmark_border_rounded);
              }
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.56,
                ),
                itemCount: f.data!.length,
                itemBuilder: (_, i) => OutfitCard(outfit: f.data![i]),
              );
            },
          );
        },
      ),
    );
  }

  Widget _msg(String text, {IconData? icon}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                    color: AppColors.blushSoft, shape: BoxShape.circle),
                child: Icon(icon, size: 34, color: AppColors.blushDark),
              ),
              const SizedBox(height: 14),
            ],
            Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted)),
          ]),
        ),
      );
}
