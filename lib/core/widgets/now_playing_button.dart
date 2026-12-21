import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../features/player/bloc/player_bloc.dart';
import '../../features/player/bloc/player_event.dart';
import '../../features/player/bloc/player_state.dart';
import '../../features/player/cubit/player_launch_cubit.dart';
import '../../features/player/widgets/player_launch.dart';
import '../models/song.dart';
import 'rotating_artwork.dart';

class NowPlayingButton extends StatelessWidget {
  const NowPlayingButton({super.key, required this.onOpen});

  /// Opens the full player.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      PlayerBloc,
      PlayerState,
      ({Song? song, double progress, Uint8List? artwork, bool isPlaying})
    >(
      selector: (state) => (
        song: state.currentSong,
        progress: state.progress,
        artwork: state.artwork,
        isPlaying: state.isPlaying,
      ),
      builder: (context, data) {
        final colors = Theme.of(context).colorScheme;
        final bloc = context.read<PlayerBloc>();
        final hasSong = data.song != null;
        final onTap = hasSong
            ? onOpen
            : () => bloc.add(const ShuffleAllRequested());
        final onLongPress = hasSong
            ? () {
                HapticFeedback.mediumImpact();
                bloc.add(const PlayPauseToggled());
              }
            : null;

        return Semantics(
          label: hasSong ? 'Open now playing' : 'Shuffle all songs',
          button: true,
          onTap: onTap,
          onLongPress: onLongPress,
          excludeSemantics: true,
          child: SizedBox.square(
            dimension: 64,
            child: Material(
              color: Theme.of(context).cardColor,
              shape: const CircleBorder(),
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                customBorder: const CircleBorder(),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: CircularProgressIndicator(
                        value: data.progress,
                        strokeWidth: 3,
                        strokeAlign:
                            CircularProgressIndicator.strokeAlignInside,
                        backgroundColor: colors.outline,
                        color: colors.primary,
                      ),
                    ),
                    if (hasSong)
                      SizedBox.square(
                        dimension: 52,
                        // Stands aside while a tile's artwork flies up.
                        child:
                            BlocSelector<
                              PlayerLaunchCubit,
                              PlayerLaunch?,
                              bool
                            >(
                              selector: (launch) => launch?.owner == null,
                              builder: (context, mine) => ArtHero(
                                enabled: mine,
                                song: data.song,
                                radius: null,
                                child: RotatingArtwork(
                                  artwork: data.artwork,
                                  title: data.song?.title ?? '',
                                  spinning: data.isPlaying,
                                  period: const Duration(seconds: 12),
                                ),
                              ),
                            ),
                      )
                    else
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: colors.secondaryContainer,
                        foregroundColor: colors.onSurface,
                        child: const Icon(
                          PhosphorIconsRegular.shuffle,
                          size: 26,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
