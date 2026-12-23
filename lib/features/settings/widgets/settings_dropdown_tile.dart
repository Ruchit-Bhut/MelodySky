import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'settings_tile.dart';
import '../../../core/widgets/origin_menu.dart';
import '../../../core/widgets/expand_from_rect_route.dart';

typedef SettingsOption<T> = ({T value, String label, IconData? icon});

/// A row that opens a menu of choices from anywhere on the row.
class SettingsDropdownTile<T> extends StatefulWidget {
  const SettingsDropdownTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.options,
    required this.onSelected,
    this.subtitle,
  });

  final String? subtitle;

  final IconData icon;
  final String title;
  final T value;
  final List<SettingsOption<T>> options;
  final ValueChanged<T> onSelected;

  @override
  State<SettingsDropdownTile<T>> createState() =>
      _SettingsDropdownTileState<T>();
}

class _SettingsDropdownTileState<T> extends State<SettingsDropdownTile<T>> {
  final _anchor = GlobalKey();

  Future<void> _open() async {
    final rect = globalRectOf(_anchor.currentContext);
    if (rect == null) return;
    final value = await showOriginMenu<T>(
      context,
      anchor: rect,
      items: [
        for (final o in widget.options)
          OriginMenuItem(
            o.value,
            o.label,
            icon: o.icon,
            selected: o.value == widget.value,
          ),
      ],
    );
    if (value != null) widget.onSelected(value);
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.options.firstWhere(
      (option) => option.value == widget.value,
      orElse: () => widget.options.first,
    );
    return SettingsTile(
      icon: widget.icon,
      title: widget.title,
      subtitle: widget.subtitle,
      onTap: _open,
      trailing: Row(
        key: _anchor,
        mainAxisSize: .min,
        children: [
          if (current.icon != null) ...[
            Icon(current.icon, size: 18),
            const SizedBox(width: 6),
          ],
          Text(current.label, style: Theme.of(context).textTheme.bodyMedium),
          const Icon(PhosphorIconsRegular.caretDown),
        ],
      ),
    );
  }
}
