import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../player/bloc/player_bloc.dart';
import '../cubit/memories_cubit.dart';
import 'memory_sheets.dart';

/// A small note on the record label's edge when the song has memories.
class MemoryMark extends StatelessWidget {
  const MemoryMark({super.key});

  @override
  Widget build(BuildContext context) {
    final songId = context.select((PlayerBloc b) => b.state.currentSong?.id);
    final has =
        songId != null &&
        context.select((MemoriesCubit c) => c.state.forSong(songId).isNotEmpty);
    if (!has) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Memories of this song',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showMemoriesSheet(context, songId),
        child: Padding(
          // A larger touch area than the dot.
          padding: const EdgeInsets.all(8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.secondaryContainer,
              border: Border.all(color: colors.primary),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                PhosphorIconsRegular.note,
                size: 14,
                color: colors.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
