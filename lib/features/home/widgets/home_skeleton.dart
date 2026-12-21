import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/skeletons.dart';
import 'card_carousel.dart';

/// Home's shapes while the library loads.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    // Rows run off the screen, as the real ones do.
    Widget row(List<Widget> children) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Row(spacing: 12, children: children),
    );
    const title = SkeletonBox(width: 150, height: 20, radius: 4);
    return Shimmer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          crossAxisAlignment: .start,
          spacing: 20,
          children: [
            const SkeletonBox(height: 76, radius: 12),
            row([
              for (var i = 0; i < 4; i++)
                const SkeletonBox(width: 110, height: 36, radius: 18),
            ]),
            title,
            row([
              for (var i = 0; i < 4; i++)
                const SkeletonBox(
                  width: CardCarousel.size,
                  height: CardCarousel.size,
                  radius: 12,
                ),
            ]),
            title,
            const Row(
              spacing: 12,
              children: [
                Expanded(child: SkeletonBox(height: 150, radius: 12)),
                Expanded(child: SkeletonBox(height: 150, radius: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
