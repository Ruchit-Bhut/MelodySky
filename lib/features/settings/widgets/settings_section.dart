import 'package:material_ui/material_ui.dart';

/// A header above a rounded card of rows with thin dividers.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.header,
    required this.children,
  });

  final String header;
  final List<Widget> children;

  static Widget divider(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    color: Theme.of(context).colorScheme.outline,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Semantics(
              header: true,
              child: Text(
                header,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          Material(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index > 0) divider(context),
                  child,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
