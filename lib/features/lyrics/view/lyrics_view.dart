import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/widgets/skeletons.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_state.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';
import '../cubit/lyrics_cubit.dart';
import '../cubit/lyrics_state.dart';
import '../data/lyrics_repository.dart';
import '../widgets/lyrics_menu.dart';
import '../widgets/lyrics_search.dart';
import '../widgets/synced_lyrics.dart';

/// The player's lyrics mode, where the record was.
class LyricsView extends StatelessWidget {
  const LyricsView({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => LyricsCubit(
      context.read<PlayerBloc>(),
      context.read<LyricsRepository>(),
      context.read<SettingsCubit>(),
    ),
    child: BlocSelector<PlayerBloc, PlayerState, Song?>(
      selector: (state) => state.currentSong,
      builder: (context, song) => Stack(
        children: [
          Positioned.fill(
            child: BlocBuilder<LyricsCubit, LyricsState>(
              builder: (context, state) => _Body(state: state, song: song),
            ),
          ),
          if (song != null)
            Positioned(
              top: 0,
              right: 4,
              child: IconButton(
                tooltip: 'Lyrics options',
                icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
                onPressed: () => showLyricsMenu(context, song),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Body extends StatelessWidget {
  const _Body({required this.state, required this.song});

  final LyricsState state;
  final Song? song;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LyricsCubit>();
    return BlocSelector<SettingsCubit, SettingsState, double>(
      selector: (settings) => settings.lyricsSize.fontSize,
      builder: (context, fontSize) => switch (state) {
        LyricsLoading() => const _Loading(),
        final LyricsSynced lyrics => SyncedLyrics(
          lyrics: lyrics,
          fontSize: fontSize,
        ),
        LyricsPlain(:final text) => FadedEdges(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            child: SizedBox(
              width: double.infinity,
              child: Text(
                text,
                style: TextStyle(fontSize: fontSize, height: 1.6),
              ),
            ),
          ),
        ),
        LyricsInstrumental() => const _Message(
          icon: PhosphorIconsRegular.musicNote,
          text: 'Instrumental',
        ),
        LyricsNotFound(:final notDownloaded) => _Message(
          icon: PhosphorIconsRegular.microphoneStage,
          text: notDownloaded
              ? 'Lyrics are not downloaded yet'
              : 'No lyrics found',
          actions: [
            if (notDownloaded)
              FilledButton.tonal(
                onPressed: cubit.refresh,
                child: const Text('Download'),
              ),
            if (song != null)
              TextButton(
                onPressed: () => showLyricsSearch(context, cubit, song!),
                child: const Text('Search lyrics'),
              ),
          ],
        ),
        LyricsError(:final message) => _Message(
          icon: PhosphorIconsRegular.cloudSlash,
          text: message,
          actions: [
            FilledButton.tonal(
              onPressed: cubit.refresh,
              child: const Text('Try again'),
            ),
          ],
        ),
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    this.actions = const [],
  });

  final IconData icon;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Icon(
            icon,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          Text(text, textAlign: TextAlign.center),
          ...actions,
        ],
      ),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Shimmer(
    child: ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        for (final width in [240.0, 300.0, 200.0, 280.0, 220.0, 260.0])
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SkeletonBox(width: width, height: 22, radius: 6),
            ),
          ),
      ],
    ),
  );
}
