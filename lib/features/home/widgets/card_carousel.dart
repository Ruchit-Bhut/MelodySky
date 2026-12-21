import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/motion_widgets.dart';

/// Square cards with two lines under each, scrolling sideways.
class CardCarousel extends StatelessWidget {
  const CardCarousel({
    super.key,
    required this.count,
    required this.itemBuilder,
  });

  final int count;
  final IndexedWidgetBuilder itemBuilder;

  static const size = 120.0;

  @override
  Widget build(BuildContext context) {
    final scale = max(MediaQuery.textScalerOf(context).scale(1), 1.0);
    return SizedBox(
      height: size + 8 + 40 * scale,
      child: StaggerScope(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: count,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) => StaggerIn(
            index: i,
            child: SizedBox(width: size, child: itemBuilder(context, i)),
          ),
        ),
      ),
    );
  }
}

/// A square picture with a name and a detail under it.
class CoverCard extends StatelessWidget {
  const CoverCard({
    super.key,
    required this.picture,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final Widget picture;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressScale(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          SizedBox.square(dimension: CardCarousel.size, child: picture),
          const SizedBox(height: 6),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}
