import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/widgets/song_artwork.dart';
import '../../memories/widgets/memory_card.dart';
import '../../memories/widgets/memory_sheets.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../cubit/on_this_day_cubit.dart';
import '../models/on_this_day.dart';

/// Songs from this date in earlier years, and memories dated today.
class OnThisDaySection extends StatelessWidget {
  const OnThisDaySection({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<OnThisDayCubit, OnThisDay>(
    builder: (context, day) {
      if (day.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'On this day',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (day.songs.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text('${day.label} you were listening to…'),
              ),
              for (final (i, song) in day.songs.indexed)
                ListTile(
                  leading: SizedBox.square(
                    dimension: 48,
                    child: SongArtwork(song: song, radius: 6, cacheWidth: 150),
                  ),
                  title: Text(song.title, maxLines: 1),
                  subtitle: Text(song.artist, maxLines: 1),
                  onTap: () => context.read<PlayerBloc>().add(
                    SongsPlayRequested(day.songs, i),
                  ),
                ),
            ],
            for (final m in day.memories)
              ListTile(
                leading: const Icon(PhosphorIconsRegular.note),
                title: Text(
                  m.note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${m.songTitle} · ${memoryDate(m.when)}'),
                onTap: () => showMemorySheet(context, m),
              ),
          ],
        ),
      );
    },
  );
}
