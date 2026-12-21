import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../cubit/wrapped_banner_cubit.dart';
import '../models/wrapped_period.dart';
import '../view/wrapped_page.dart';

/// Announces a story that has not been opened yet.
class WrappedBanner extends StatelessWidget {
  const WrappedBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return BlocBuilder<WrappedBannerCubit, WrappedPeriod?>(
      builder: (context, period) {
        if (period == null) return const SizedBox.shrink();
        final banner = context.read<WrappedBannerCubit>();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Material(
            color: colors.secondary,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              textColor: colors.onSecondary,
              iconColor: colors.onSecondary,
              title: Text('Your ${period.title} Wrapped is ready'),
              subtitle: const Text('Tap to watch'),
              trailing: IconButton(
                tooltip: 'Dismiss',
                color: colors.onSecondary,
                icon: const Icon(PhosphorIconsRegular.x),
                onPressed: () => banner.dismiss(period),
              ),
              onTap: () {
                Navigator.of(context).push(WrappedPage.route(period));
                banner.dismiss(period);
              },
            ),
          ),
        );
      },
    );
  }
}
