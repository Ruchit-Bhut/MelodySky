import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/container_transform.dart';
import '../../../core/widgets/generated_cover.dart';
import '../cubit/home_state.dart';
import '../view/mix_page.dart';

/// Mixes two to a row on a phone, more on wider screens.
class MixGrid extends StatelessWidget {
  const MixGrid({super.key, required this.mixes});

  final List<HomeMix> mixes;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / 180).floor().clamp(2, 5);
        return Column(
          spacing: 12,
          children: [
            for (var i = 0; i < mixes.length; i += columns)
              Row(
                crossAxisAlignment: .start,
                spacing: 12,
                children: [
                  for (var j = i; j < i + columns; j++)
                    Expanded(
                      child: j < mixes.length
                          ? _MixCard(mixes[j])
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
          ],
        );
      },
    ),
  );
}

class _MixCard extends StatelessWidget {
  const _MixCard(this.item);

  final HomeMix item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mix = item.mix;
    return ContainerTransform(
      color: theme.cardColor,
      radius: 12,
      page: (_) => MixPage(mix: mix),
      closed: (context, open) => Material(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              AspectRatio(aspectRatio: 1.6, child: GeneratedCover(mix.name)),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(
                      mix.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      mix.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
