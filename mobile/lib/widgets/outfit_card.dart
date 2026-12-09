import 'package:material_ui/material_ui.dart';

import '../models/outfit.dart';
import '../screens/outfit/outfit_detail_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../theme/app_theme.dart';
import 'half_star_rating.dart';
import 'outfit_image.dart';
import 'user_avatar.dart';

class OutfitCard extends StatelessWidget {
  final Outfit outfit;
  /// Uzun basınca (ör. kendi kombinlerinde silme için).
  final VoidCallback? onLongPress;
  const OutfitCard({super.key, required this.outfit, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => OutfitDetailScreen(outfitId: outfit.id)),
        ),
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: OutfitImage(outfitId: outfit.id),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => openProfile(
                        context, outfit.ownerId, outfit.ownerName),
                    child: Row(children: [
                      UserAvatar(
                          uid: outfit.ownerId,
                          name: outfit.ownerName,
                          radius: 11),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('@${outfit.ownerName}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink)),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      HalfStarRating(value: outfit.avgRating, size: 16),
                      const SizedBox(width: 4),
                      Text('(${outfit.ratingCount})',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                  if (outfit.ai != null) ...[
                    const SizedBox(height: 4),
                    Text('AI: ${outfit.ai!.score.toStringAsFixed(1)} / 5',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.blushDark)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
