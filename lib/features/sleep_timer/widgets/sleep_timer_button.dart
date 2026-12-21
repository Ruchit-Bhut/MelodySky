import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/utils/format.dart';
import '../cubit/sleep_timer_cubit.dart';
import '../cubit/sleep_timer_state.dart';
import 'sleep_timer_sheet.dart';

/// A moon that turns orange and counts down while the timer runs.
class SleepTimerButton extends StatelessWidget {
  const SleepTimerButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return BlocBuilder<SleepTimerCubit, SleepTimerState>(
      builder: (context, state) {
        final on = state is! SleepTimerOff;
        final color = on ? colors.primary : colors.onSurfaceVariant;
        final left = state.remaining;
        final time = left == null ? null : formatTime(left);
        return Semantics(
          button: true,
          label: !on
              ? 'Sleep timer'
              : 'Sleep timer on${time == null ? '' : ', $time left'}',
          excludeSemantics: true,
          onTap: () => showSleepTimerSheet(context),
          child: InkResponse(
            onTap: () => showSleepTimerSheet(context),
            child: SizedBox(
              width: 56,
              height: 48,
              child: Column(
                mainAxisAlignment: .center,
                children: [
                  Icon(PhosphorIconsRegular.moonStars, color: color),
                  if (time != null)
                    Text(
                      time,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 12, color: color),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
