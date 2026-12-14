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
    return Container(
      decoration: AppDeco.card(),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppDeco.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => OutfitDetailScreen(outfitId: outfit.id)),
          ),
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Fotoğraf: kalan alanı doldurur, köşeleri yuvarlak.
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppDeco.radius - 6),
                    child: Stack(fit: StackFit.expand, children: [
                      OutfitImage(outfitId: outfit.id),
                      if (outfit.ai != null)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Pill(
                            'AI ${outfit.ai!.score.toStringAsFixed(1)}',
                            icon: Icons.auto_awesome,
                            background: Colors.white.withValues(alpha: 0.92),
                          ),
                        ),
                      if (outfit.ratingCount > 0)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Pill(
                            outfit.avgRating.toStringAsFixed(1),
                            icon: Icons.star_rounded,
                            background: Colors.white.withValues(alpha: 0.92),
                            foreground: AppColors.ink,
                          ),
                        ),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(5, 9, 5, 4),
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
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: AppColors.ink)),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          HalfStarRating(value: outfit.avgRating, size: 15),
                          const SizedBox(width: 4),
                          Text('(${outfit.ratingCount})',
                              style: const TextStyle(
                                  fontSize: 11.5, color: AppColors.muted)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
