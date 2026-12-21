import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/motion.dart';
import '../../../../core/widgets/motion_widgets.dart';
import '../../../../core/widgets/rotating_artwork.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../../settings/cubit/settings_state.dart';
import '../../bloc/player_bloc.dart';
import '../../bloc/player_event.dart';
import '../../bloc/player_state.dart';
import '../../cubit/lyrics_mode_cubit.dart';
import '../../cubit/seek_drag_cubit.dart';
import 'record_disc.dart';
import 'tonearm.dart';

/// A record player: the record exactly in the middle of the screen, the arm
/// lying over it from the top right without taking room of its own.
///
/// Tapping the record plays or pauses, swiping it changes song.
class Turntable extends StatefulWidget {
  const Turntable({super.key, required this.mini});

  /// Towards 1 the record becomes a small one in the lyrics header, arm gone.
  final Animation<double> mini;

  /// Seen from the folder chip and the seek bar's line these are 20 and 28 px:
  /// both have some empty touch area of their own.
  static const above = 14.0;
  static const below = 10.0;

  /// Both sides of the record together.
  static const margin = 64.0;

  /// The record that suits [room] under the title.
  static double diameterFor(double width, double room) =>
      max([width - margin, room * 0.9, room - above - below].reduce(min), 0.0);

  @override
  State<Turntable> createState() => _TurntableState();
}

class _TurntableState extends State<Turntable>
    with SingleTickerProviderStateMixin {
  /// The record turning over for a new song.
  late final AnimationController _flip;
  TickerFuture? _flipped;

  @override
  void initState() {
    super.initState();
    _flip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  void _newSong(BuildContext context, PlayerState state) {
    // Not while the player is still opening: the cover is flying in then.
    final opening = ModalRoute.of(context)?.animation?.isCompleted == false;
    if (opening || Motion.of(context).reduced) return;
    _flipped = _flip.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => BlocListener<PlayerBloc, PlayerState>(
    listenWhen: (previous, current) =>
        previous.currentSong != null &&
        current.currentSong != null &&
        previous.currentSong!.id != current.currentSong!.id,
    listener: _newSong,
    child: LayoutBuilder(builder: _table),
  );

  Widget _table(BuildContext context, BoxConstraints box) {
    final width = box.maxWidth;
    // The box is made to measure; see [Turntable.diameterFor].
    final diameter = max(
      min(
        width - Turntable.margin,
        box.maxHeight - Turntable.above - Turntable.below,
      ),
      0.0,
    );
    final platter = diameter * RecordDisc.platterScale;
    return SizedBox(
      width: width,
      height: box.maxHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: (width - platter) / 2,
            top: Turntable.above - (platter - diameter) / 2,
            width: platter,
            height: platter,
            child: _Record(diameter: diameter, flip: _flip),
          ),
          Positioned.fill(
            child: FadeTransition(
              opacity: widget.mini.drive(
                Tween<double>(
                  begin: 1,
                  end: 0,
                ).chain(CurveTween(curve: const Interval(0, 0.3))),
              ),
              child: RouteReveal(
                order: 1,
                child: Tonearm(
                  flipping: () => _flip.isAnimating ? _flipped : null,
                  geometry: ArmGeometry(
                    width: width,
                    top: Turntable.above,
                    diameter: diameter,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The record and what a finger can do with it.
class _Record extends StatefulWidget {
  const _Record({required this.diameter, required this.flip});

  final double diameter;
  final Animation<double> flip;

  @override
  State<_Record> createState() => _RecordState();
}

class _RecordState extends State<_Record> {
  static const _swipeVelocity = 250.0;

  /// A flick this fast and flat is a swipe, even while scratching is on.
  static const _flickVelocity = 700.0;

  /// One turn of the record under the finger.
  static const _scratchTurn = Duration(seconds: 10);

  bool _held = false;
  Offset _last = Offset.zero;
  Duration _from = Duration.zero;
  double _turned = 0;
  double _travel = 0;

  PlayerBloc get _player => context.read<PlayerBloc>();

  void _toggle() => _player.add(const PlayPauseToggled());

  void _swipe(double velocity, double minimum) {
    if (velocity.abs() < minimum) return;
    HapticFeedback.selectionClick();
    _player.add(
      velocity < 0 ? const NextRequested() : const PreviousRequested(),
    );
  }

  Offset _fromCentre(Offset local) {
    final half = widget.diameter * RecordDisc.platterScale / 2;
    return local - Offset(half, half);
  }

  void _start(DragStartDetails details) {
    _last = _fromCentre(details.localPosition);
    _from = _player.state.position;
    _turned = 0;
    _travel = 0;
    setState(() => _held = true);
  }

  void _update(DragUpdateDetails details) {
    final now = _fromCentre(details.localPosition);
    var delta = now.direction - _last.direction;
    // The short way round, across the half turn where the angle wraps.
    if (delta > pi) delta -= 2 * pi;
    if (delta < -pi) delta += 2 * pi;
    _travel += (now - _last).distance;
    _last = now;
    _turned += delta;
    RotatingArtwork.turns.value =
        (RotatingArtwork.turns.value + delta / (2 * pi)) % 1;
    final duration = _player.state.duration;
    if (duration == Duration.zero || _travel < kTouchSlop) return;
    var target = _from + _scratchTurn * (_turned / (2 * pi));
    if (target < Duration.zero) target = Duration.zero;
    if (target > duration) target = duration;
    context.read<SeekDragCubit>()
      ..start(_from)
      ..update(target);
  }

  void _end(Offset velocity) {
    setState(() => _held = false);
    final target = context.read<SeekDragCubit>().end();
    if (_travel < kTouchSlop) return _toggle();
    final flick =
        velocity.dx.abs() > 2 * velocity.dy.abs() && _turned.abs() < pi / 3;
    if (flick && velocity.dx.abs() >= _flickVelocity) {
      return _swipe(velocity.dx, _flickVelocity);
    }
    if (target != null) _player.add(SeekRequested(target));
  }

  @override
  Widget build(BuildContext context) {
    final disc = RecordDisc(
      diameter: widget.diameter,
      held: _held,
      flip: widget.flip,
    );
    // Small in the lyrics header, a tap only brings the player back.
    if (context.watch<LyricsModeCubit>().state) {
      return Semantics(
        label: 'Back to the record player',
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: context.read<LyricsModeCubit>().hide,
          child: disc,
        ),
      );
    }
    return BlocSelector<PlayerBloc, PlayerState, bool>(
      selector: (state) => state.isPlaying,
      builder: (context, playing) => Semantics(
        label: 'Record player, ${playing ? 'playing' : 'paused'}',
        button: true,
        onTap: _toggle,
        child: BlocSelector<SettingsCubit, SettingsState, bool>(
          selector: (state) => state.scratchToSeek,
          builder: (context, scratch) => scratch
              ? RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  gestures: {
                    _GrabRecognizer:
                        GestureRecognizerFactoryWithHandlers<_GrabRecognizer>(
                          _GrabRecognizer.new,
                          (recognizer) => recognizer
                            ..onStart = _start
                            ..onUpdate = _update
                            ..onEnd = ((d) => _end(d.velocity.pixelsPerSecond))
                            ..onCancel = () => _end(Offset.zero),
                        ),
                  },
                  child: disc,
                )
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _toggle,
                  onHorizontalDragEnd: (details) =>
                      _swipe(details.primaryVelocity ?? 0, _swipeVelocity),
                  child: disc,
                ),
        ),
      ),
    );
  }
}

/// Claims the touch at once, so turning the record never scrolls the page.
class _GrabRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
