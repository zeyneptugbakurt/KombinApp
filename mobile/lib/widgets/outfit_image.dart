import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../services/outfit_service.dart';
import '../theme/app_theme.dart';

/// Kombin fotoğrafını Firestore'daki outfit_images/{outfitId} belgesinden gösterir.
class OutfitImage extends StatelessWidget {
  final String outfitId;
  final BoxFit fit;
  const OutfitImage({super.key, required this.outfitId, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: OutfitService().imageBytes(outfitId),
      builder: (context, snap) {
        if (snap.hasData && snap.data != null) {
          return Image.memory(snap.data!, fit: fit, gaplessPlayback: true);
        }
        return Container(
          color: AppColors.butter.withValues(alpha: 0.3),
          alignment: Alignment.center,
          child: snap.connectionState == ConnectionState.done
              ? const Icon(Icons.image_not_supported_outlined,
                  color: AppColors.muted)
              : null,
        );
      },
    );
  }
}
