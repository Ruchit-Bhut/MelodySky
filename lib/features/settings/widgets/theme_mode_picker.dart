import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/motion.dart';
import '../cubit/settings_state.dart';

/// System, Light and Dark as three buttons; the chosen one's picture plays.
class ThemeModePicker extends StatelessWidget {
  const ThemeModePicker({
    super.key,
    required this.mode,
    required this.onSelected,
  });

  final AppThemeMode mode;
  final ValueChanged<AppThemeMode> onSelected;

  static const _labels = {
    AppThemeMode.system: 'System',
    AppThemeMode.light: 'Light',
    AppThemeMode.dark: 'Dark',
  };

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Row(
      spacing: 8,
      children: [
        for (final MapEntry(:key, :value) in _labels.entries)
          Expanded(
            child: _ModeButton(
              label: value,
              asset: 'assets/lottie/theme_${key.name}.json',
              selected: key == mode,
              onTap: () => onSelected(key),
            ),
          ),
      ],
    ),
  );
}

class _ModeButton extends StatefulWidget {
  const _ModeButton({
    required this.label,
    required this.asset,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String asset;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ModeButton> createState() => _ModeButtonState();
}

class _ModeButtonState extends State<_ModeButton>
    with SingleTickerProviderStateMixin {
  // At rest on the last frame, which is the finished picture.
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
    value: 1,
  );

  void _replay() {
    if (!Motion.of(context).reduced) _play.forward(from: 0);
  }

  @override
  void didUpdateWidget(_ModeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) _replay();
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = widget.selected ? colors.primary : colors.onSurfaceVariant;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: widget.selected ? colors.primary : colors.outline,
        width: widget.selected ? 2 : 1,
      ),
    );
    return Semantics(
      button: true,
      selected: widget.selected,
      child: Material(
        color: widget.selected ? colors.secondaryContainer : Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (widget.selected) _replay();
            widget.onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                SizedBox.square(
                  dimension: 48,
                  child: Lottie.asset(
                    widget.asset,
                    controller: _play,
                    delegates: LottieDelegates(
                      values: [
                        ValueDelegate.color(const ['**'], value: color),
                        ValueDelegate.strokeColor(const ['**'], value: color),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
