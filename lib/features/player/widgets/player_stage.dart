import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/motion.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../lyrics/view/lyrics_view.dart';
import '../cubit/lyrics_mode_cubit.dart';
import 'player_title_row.dart';
import 'seek_bar.dart';
import 'turntable/turntable.dart';

/// Everything from the title to the seek bar. In lyrics mode the record shrinks
/// into the header and the lines take its place; the seek bar never moves.
class PlayerStage extends StatefulWidget {
  const PlayerStage({super.key, required this.onOpenFolder});

  final ValueChanged<String> onOpenFolder;

  @override
  State<PlayerStage> createState() => _PlayerStageState();
}

enum _Part { title, lyrics, header, table, seek }

class _PlayerStageState extends State<PlayerStage>
    with SingleTickerProviderStateMixin {
  /// 0 is the turntable, 1 the lyrics.
  late final AnimationController _mode;

  @override
  void initState() {
    super.initState();
    _mode = AnimationController(
      vsync: this,
      value: context.read<LyricsModeCubit>().state ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _mode.dispose();
    super.dispose();
  }

  /// Gone by halfway, so two layouts are never read over each other.
  Widget _leaving(Widget child, {required bool open}) => IgnorePointer(
    ignoring: open,
    child: ExcludeSemantics(
      excluding: open,
      child: FadeTransition(
        opacity: _mode.drive(
          Tween<double>(
            begin: 1,
            end: 0,
          ).chain(CurveTween(curve: const Interval(0, 0.5))),
        ),
        child: child,
      ),
    ),
  );

  Widget _arriving(Widget child, {required bool open}) => IgnorePointer(
    ignoring: !open,
    // Built only while it can be seen, so no lyrics load behind the record.
    child: AnimatedBuilder(
      animation: _mode,
      child: child,
      builder: (context, child) => _mode.value == 0
          ? const SizedBox.shrink()
          : FadeTransition(
              opacity: _mode.drive(CurveTween(curve: const Interval(0.4, 1))),
              child: child,
            ),
    ),
  );

  @override
  Widget build(BuildContext context) => BlocConsumer<LyricsModeCubit, bool>(
    listener: (context, open) => _mode.animateTo(
      open ? 1 : 0,
      duration: Motion.of(context).emphasized,
      curve: Motion.emphasizedCurve,
    ),
    builder: (context, open) => CustomMultiChildLayout(
      delegate: _StageLayout(_mode),
      children: [
        LayoutId(
          id: _Part.title,
          // The long title stops running while it is out of sight.
          child: TickerMode(
            enabled: !open,
            child: _leaving(
              RouteReveal(
                order: 0,
                child: PlayerTitleRow(onOpenFolder: widget.onOpenFolder),
              ),
              open: open,
            ),
          ),
        ),
        LayoutId(
          id: _Part.lyrics,
          child: _arriving(const LyricsView(), open: open),
        ),
        LayoutId(
          id: _Part.header,
          child: _arriving(const PlayerCompactHeader(), open: open),
        ),
        LayoutId(
          id: _Part.table,
          child: Turntable(mini: _mode),
        ),
        LayoutId(
          id: _Part.seek,
          child: const RouteReveal(order: 2, child: SeekBar()),
        ),
      ],
    ),
  );
}

class _StageLayout extends MultiChildLayoutDelegate {
  _StageLayout(this.mode) : super(relayout: mode);

  final Animation<double> mode;

  /// The mini record's size and place in the header.
  static const _mini = 56.0;
  static const _miniLeft = 24.0;

  @override
  void performLayout(Size size) {
    final wide = BoxConstraints.tightFor(width: size.width);
    final title = layoutChild(_Part.title, wide).height;
    final header = layoutChild(_Part.header, wide).height;
    final seek = layoutChild(_Part.seek, wide).height;

    // The record sits just above the bar; spare room is split around it.
    final room = max(size.height - title - seek, 0.0);
    final diameter = Turntable.diameterFor(size.width, room);
    final height = min(diameter + Turntable.above + Turntable.below, room);
    final top = title + (room - height) / 2;

    const miniWidth = _mini + Turntable.margin;
    const miniHeight = _mini + Turntable.above + Turntable.below;
    final table = Rect.lerp(
      Rect.fromLTWH(0, top, size.width, height),
      Rect.fromLTWH(
        _miniLeft + _mini / 2 - miniWidth / 2,
        header / 2 - Turntable.above - _mini / 2,
        miniWidth,
        miniHeight,
      ),
      mode.value,
    )!;
    layoutChild(_Part.table, BoxConstraints.tight(table.size));
    final seekTop = top + height;
    // Nothing in it until lyrics mode, where it may not be given less than 0.
    layoutChild(
      _Part.lyrics,
      BoxConstraints.tight(Size(size.width, max(seekTop - header, 0))),
    );

    positionChild(_Part.title, Offset.zero);
    positionChild(_Part.header, Offset.zero);
    positionChild(_Part.lyrics, Offset(0, header));
    positionChild(_Part.table, table.topLeft);
    positionChild(_Part.seek, Offset(0, seekTop));
  }

  @override
  bool shouldRelayout(_StageLayout old) => old.mode != mode;
}
