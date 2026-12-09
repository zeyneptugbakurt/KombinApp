import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// 5 yıldız, buçuk destekli (0.5 adım). Yıldızın sol yarısına dokunmak .5,
/// sağ yarısına dokunmak tam puan verir. [onChanged] null ise sadece gösterir.
class HalfStarRating extends StatelessWidget {
  final double value;
  final ValueChanged<double>? onChanged;
  final double size;

  const HalfStarRating({
    super.key,
    required this.value,
    this.onChanged,
    this.size = 28,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final starIndex = i + 1;
        IconData icon;
        if (value >= starIndex) {
          icon = Icons.star_rounded;
        } else if (value >= starIndex - 0.5) {
          icon = Icons.star_half_rounded;
        } else {
          icon = Icons.star_outline_rounded;
        }
        final star = Icon(icon, color: AppColors.star, size: size);
        if (onChanged == null) return star;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            final isLeftHalf = d.localPosition.dx < size / 2;
            onChanged!(isLeftHalf ? starIndex - 0.5 : starIndex.toDouble());
          },
          child: star,
        );
      }),
    );
  }
}
