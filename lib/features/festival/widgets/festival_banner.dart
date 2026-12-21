import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../home/view/mix_page.dart';
import '../../library/cubit/library_cubit.dart';
import '../../wrapped/models/wrapped_period.dart';
import '../../wrapped/view/wrapped_page.dart';
import '../cubit/festival_cubit.dart';

/// "Happy Navratri" on the festival's first day, until dismissed.
class FestivalBanner extends StatelessWidget {
  const FestivalBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return BlocBuilder<FestivalCubit, FestivalState>(
      builder: (context, state) {
        final festival = state.festival;
        if (!state.banner || festival == null) return const SizedBox.shrink();
        final cubit = context.read<FestivalCubit>();
        final mix = festival.mix(context.read<LibraryCubit>().state.songs);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Material(
            color: colors.secondary,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              textColor: colors.onSecondary,
              iconColor: colors.onSecondary,
              leading: Text(
                festival.mark,
                style: const TextStyle(fontSize: 24),
              ),
              title: Text(festival.banner),
              trailing: IconButton(
                tooltip: 'Dismiss',
                color: colors.onSecondary,
                icon: const Icon(PhosphorIconsRegular.x),
                onPressed: cubit.dismissBanner,
              ),
              onTap: () {
                final navigator = Navigator.of(context);
                if (festival.wrapped) {
                  navigator.push(
                    WrappedPage.route(WrappedPeriod.lastYear(DateTime.now())),
                  );
                } else if (mix != null) {
                  navigator.push(
                    MaterialPageRoute<void>(builder: (_) => MixPage(mix: mix)),
                  );
                }
                cubit.dismissBanner();
              },
            ),
          ),
        );
      },
    );
  }
}
