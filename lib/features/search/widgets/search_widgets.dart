import '../../../core/widgets/gradient_background.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../data/search_engine.dart';

/// [text] with the parts that match [query] in a heavier weight.
class Highlighted extends StatelessWidget {
  const Highlighted(this.text, this.query, {super.key, this.style});

  final String text;
  final String query;
  final TextStyle? style;

  /// The pieces of [text], and whether each one matched.
  static List<(String, bool)> split(String text, String query) {
    final (folded, places) = foldWithPlaces(text);
    final hit = List.filled(text.length, false);
    for (final word in wordsOf(query)) {
      for (
        var at = folded.indexOf(word);
        at >= 0;
        at = folded.indexOf(word, at + word.length)
      ) {
        for (var i = places[at]; i <= places[at + word.length - 1]; i++) {
          hit[i] = true;
        }
      }
    }
    final pieces = <(String, bool)>[];
    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      if (i == text.length || hit[i] != hit[start]) {
        pieces.add((text.substring(start, i), hit[start]));
        start = i;
      }
    }
    return pieces;
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Text.rich(
      TextSpan(
        children: [
          for (final (piece, matched) in split(text, query))
            TextSpan(
              text: piece,
              style: matched
                  ? TextStyle(color: onSurface, fontWeight: FontWeight.w600)
                  : const TextStyle(fontWeight: FontWeight.w400),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// A pill to choose with. Filled like the active nav tab when selected.
class SearchChip extends StatelessWidget {
  const SearchChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.onGlow = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;

  /// Standing on a screen's glow: frosted like the search bar there.
  final bool onGlow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: !selected
            ? onGlow
                  ? glassFillOf(context)
                  : colors.secondaryContainer
            : isDark
            ? AppColors.darkTextPrimary
            : AppColors.lightNavActive,
        shape: StadiumBorder(
          side: selected ? BorderSide.none : glassEdge(context),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                color: !selected
                    ? colors.onSurface
                    : isDark
                    ? AppColors.darkBackground
                    : AppColors.lightBackground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
