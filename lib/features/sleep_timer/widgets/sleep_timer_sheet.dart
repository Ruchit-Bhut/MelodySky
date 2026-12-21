import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/motion.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../cubit/sleep_timer_cubit.dart';
import '../cubit/sleep_timer_state.dart';

Future<void> showSleepTimerSheet(BuildContext context) {
  final cubit = context.read<SleepTimerCubit>();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).cardColor,
    builder: (sheetContext) {
      void run(VoidCallback action) {
        Navigator.pop(sheetContext);
        action();
      }

      return SafeArea(
        child: SingleChildScrollView(
          child: StaggerScope(
            step: Motion.of(sheetContext).sheetStagger,
            child: Column(
              mainAxisSize: .min,
              children: [
                for (final (i, minutes) in [5, 10, 15, 30, 45, 60].indexed)
                  StaggerIn(
                    index: i,
                    child: ListTile(
                      title: Text('$minutes min'),
                      onTap: () =>
                          run(() => cubit.start(Duration(minutes: minutes))),
                    ),
                  ),
                ListTile(
                  title: const Text('Custom…'),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: sheetContext,
                      initialTime: TimeOfDay.now(),
                      helpText: 'Stop music at',
                    );
                    if (picked == null || !sheetContext.mounted) return;
                    run(() => cubit.start(timeUntil(picked, DateTime.now())));
                  },
                ),
                ListTile(
                  title: const Text('End of current song'),
                  onTap: () => run(cubit.startEndOfSong),
                ),
                BlocBuilder<SleepTimerCubit, SleepTimerState>(
                  bloc: cubit,
                  builder: (context, state) => state is SleepTimerOff
                      ? const SizedBox(height: 8)
                      : Padding(
                          padding: const EdgeInsets.all(16),
                          child: Wrap(
                            spacing: 12,
                            children: [
                              FilledButton.tonal(
                                onPressed: () => run(cubit.extend),
                                child: const Text('Add 5 min'),
                              ),
                              FilledButton.tonal(
                                onPressed: () => run(cubit.cancel),
                                child: const Text('Turn off'),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// The wait until the next time the clock shows [time].
Duration timeUntil(TimeOfDay time, DateTime now) {
  var at = DateTime(now.year, now.month, now.day, time.hour, time.minute);
  if (!at.isAfter(now)) {
    at = DateTime(now.year, now.month, now.day + 1, time.hour, time.minute);
  }
  return at.difference(now);
}
