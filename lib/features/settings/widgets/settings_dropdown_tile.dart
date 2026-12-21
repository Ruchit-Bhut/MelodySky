import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'settings_tile.dart';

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
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final current = widget.options.firstWhere(
      (option) => option.value == widget.value,
      orElse: () => widget.options.first,
    );
    return SettingsTile(
      icon: widget.icon,
      title: widget.title,
      subtitle: widget.subtitle,
      onTap: () => _menu.isOpen ? _menu.close() : _menu.open(),
      trailing: MenuAnchor(
        controller: _menu,
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(colors.surfaceContainerHigh),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        menuChildren: [
          for (final option in widget.options)
            Semantics(
              selected: option.value == widget.value,
              child: MenuItemButton(
                leadingIcon: option.icon == null ? null : Icon(option.icon),
                trailingIcon: Icon(
                  PhosphorIconsRegular.check,
                  color: option.value == widget.value
                      ? colors.primary
                      : Colors.transparent,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  widget.onSelected(option.value);
                },
                child: Text(option.label),
              ),
            ),
        ],
        child: Row(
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
      ),
    );
  }
}
