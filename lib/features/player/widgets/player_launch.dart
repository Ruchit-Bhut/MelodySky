import 'dart:math';
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/song.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/expand_from_rect_route.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/rotating_artwork.dart';
import '../../../core/widgets/song_artwork.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../cubit/player_launch_cubit.dart';
import '../view/full_player_page.dart';

/// The floating bar's Now Playing button, which the player closes into.
final nowPlayingKey = GlobalKey(debugLabel: 'now playing');

String artTag(String? songId) => 'art-$songId';

/// Opens the player out of [context]'s widget.
Future<void> openPlayerFrom(
  BuildContext context, {
  Object? owner,
  String? songId,
  BorderRadius radius = BorderRadius.zero,
  Color? color,
}) async {
  final launch = context.read<PlayerLaunchCubit>();
  final from = globalRectOf(context);
  // A second tap while the player is on its way is ignored.
  if (from == null || launch.state != null) return;
  final theme = Theme.of(context);
  // Only the first page has the button to close back into.
  final hasButton = ModalRoute.of(context)?.isFirst ?? false;
  final route = ExpandFromRectRoute<void>(
    builder: (_) => const FullPlayerPage(),
    from: from,
    fromRadius: radius,
    fromColor: color ?? theme.scaffoldBackgroundColor,
    closeRect: hasButton
        ? () => globalRectOf(nowPlayingKey.currentContext)
        : null,
    closeColor: theme.cardColor,
    duration: Motion.of(context).emphasized,
  );
  // In place behind the player, ready to be closed into however that happens.
  context.read<NavCubit>().showBar();
  launch.start(owner, songId);
  final done = Navigator.of(context).push(route);
  void opened(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    route.animation!.removeStatusListener(opened);
    launch.finish();
  }

  if (route.animation!.isCompleted) {
    // With motion off there is no flight to wait for.
    WidgetsBinding.instance.addPostFrameCallback((_) => launch.finish());
  } else {
    route.animation!.addStatusListener(opened);
  }
  await done;
  if (!launch.isClosed) launch.finish();
}

/// The corner radius of a cover [side] wide on its flight from [from] to [to]:
/// tied to its size rather than to time, so it is a circle exactly on arrival.
@visibleForTesting
double flightRadius({
  required double corner,
  required double side,
  required double from,
  required double to,
}) {
  final grown = to > from ? ((side - from) / (to - from)).clamp(0.0, 1.0) : 1.0;
  return lerpDouble(corner, side / 2, grown)!;
}

/// Artwork that can fly into the player's disc.
class ArtHero extends StatelessWidget {
  const ArtHero({
    super.key,
    required this.enabled,
    required this.song,
    required this.radius,
    required this.child,
  });

  final bool enabled;
  final Song? song;

  /// The corners it starts with, on their way to a circle. Null when it is
  /// round already.
  final double? radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: enabled,
    child: Hero(
      // A new key drops the empty space a flight leaves behind.
      key: ValueKey(enabled),
      tag: artTag(song?.id),
      // The flight layer has no text style, so a letter cover would be drawn
      // with the yellow underline Flutter uses for that.
      flightShuttleBuilder: (context, animation, direction, fromHero, to) =>
          Material(
            type: MaterialType.transparency,
            child: _shuttle(animation, direction, fromHero, to),
          ),
      child: child,
    ),
  );

  Widget _shuttle(
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromHero,
    BuildContext to,
  ) {
    final corner = radius;
    // A round cover only grows or shrinks, turning as it goes.
    if (corner == null || direction == HeroFlightDirection.pop) {
      return (to.widget as Hero).child;
    }
    final song = this.song;
    double sideOf(BuildContext hero) {
      final box = hero.findRenderObject();
      return box is RenderBox && box.hasSize ? box.size.shortestSide : 0;
    }

    final from = sideOf(fromHero);
    final end = sideOf(to);
    // It lands on a turning label, so it turns there on the way: none of
    // the angle at the start, all of it on arrival.
    double turns() {
      final value = RotatingArtwork.turns.value;
      return value > 0.5 ? value - 1 : value;
    }

    final start = turns();
    return LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: Listenable.merge([animation, RotatingArtwork.turns]),
        builder: (context, art) => Transform.rotate(
          angle: (turns() - start * (1 - animation.value)) * 2 * pi,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              flightRadius(
                corner: corner,
                side: box.biggest.shortestSide,
                from: from,
                to: end,
              ),
            ),
            child: art,
          ),
        ),
        child: SongArtwork(song: song, radius: 0),
      ),
    );
  }
}

/// Wraps a song's tile: tapping it plays and grows the player out of it.
///
/// [builder] gets the tap handler for the tile's own ripple. Put
/// [LaunchArtwork] around the tile's picture.
class PlayerLaunchTile extends StatefulWidget {
  const PlayerLaunchTile({
    super.key,
    required this.song,
    required this.onTap,
    required this.builder,
    this.radius = BorderRadius.zero,
    this.color,
    this.press = true,
  });

  final Song? song;

  /// Starts the music.
  final VoidCallback onTap;
  final Widget Function(BuildContext context, VoidCallback open) builder;
  final BorderRadius radius;

  /// The tile's background; the page colour when null.
  final Color? color;

  /// Off for tiles that already shrink when pressed.
  final bool press;

  @override
  State<PlayerLaunchTile> createState() => _PlayerLaunchTileState();
}

class _PlayerLaunchTileState extends State<PlayerLaunchTile> {
  @override
  Widget build(BuildContext context) {
    final tile = _LaunchScope(
      owner: this,
      song: widget.song,
      child: Builder(
        builder: (context) => widget.builder(context, () {
          widget.onTap();
          openPlayerFrom(
            this.context,
            owner: this,
            songId: widget.song?.id,
            radius: widget.radius,
            color: widget.color,
          );
        }),
      ),
    );
    return widget.press ? PressScale(child: tile) : tile;
  }
}

class _LaunchScope extends InheritedWidget {
  const _LaunchScope({
    required this.owner,
    required this.song,
    required super.child,
  });

  final Object owner;
  final Song? song;

  @override
  bool updateShouldNotify(_LaunchScope oldWidget) => song != oldWidget.song;
}

/// The picture of the enclosing [PlayerLaunchTile].
class LaunchArtwork extends StatelessWidget {
  const LaunchArtwork({super.key, required this.child, this.radius = 8});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_LaunchScope>();
    if (scope == null) return child;
    return BlocSelector<PlayerLaunchCubit, PlayerLaunch?, bool>(
      selector: (launch) => launch?.owner == scope.owner,
      builder: (context, launching) => ArtHero(
        enabled: launching,
        song: scope.song,
        radius: radius,
        child: child,
      ),
    );
  }
}
