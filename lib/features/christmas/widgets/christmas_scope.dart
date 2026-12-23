import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../festival/cubit/festival_cubit.dart';
import '../../settings/cubit/settings_cubit.dart';

/// Whether the snow, elves and truck show: on Christmas, and not when Settings
/// ask for fewer effects.
bool christmasOn(BuildContext context) =>
    // Null where there are no settings, such as a lone widget in a test.
    context.select(
      (FestivalCubit? c) => c?.state.festival?.id == 'christmas',
    ) &&
    !context.select((SettingsCubit? c) => c?.state.reduceEffects ?? false);
