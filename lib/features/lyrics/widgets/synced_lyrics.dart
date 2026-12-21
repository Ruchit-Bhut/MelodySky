import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/theme/motion.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../../player/bloc/player_state.dart';
import '../cubit/lyrics_state.dart';
import '../models/lrc_parser.dart';

/// The lines, following the song until the user scrolls away.
class SyncedLyrics extends StatefulWidget {
  const SyncedLyrics({super.key, required this.lyrics, required this.fontSize});

  final LyricsSynced lyrics;

  /// Of the sung line; the others are a touch smaller.
  final double fontSize;

  @override
  State<SyncedLyrics> createState() => _SyncedLyricsState();
}

class _SyncedLyricsState extends State<SyncedLyrics> {
  /// Where the sung line sits, from the top of the view.
  static const _anchor = 0.35;
  static const _pause = Duration(seconds: 4);

  late List<GlobalKey> _keys = _newKeys();
  final _scroll = ScrollController();
  bool _following = true;
  Timer? _resume;

  List<GlobalKey> _newKeys() => [
    for (var i = 0; i < widget.lyrics.lines.length; i++) GlobalKey(),
  ];

  @override
  void initState() {
    super.initState();
    _scrollToCurrent(jump: true);
  }

  @override
  void didUpdateWidget(SyncedLyrics old) {
    super.didUpdateWidget(old);
    if (old.lyrics.lines != widget.lyrics.lines) {
      _keys = _newKeys();
      _follow(jump: true);
    } else if (_following &&
        (old.lyrics.index != widget.lyrics.index ||
            old.fontSize != widget.fontSize)) {
      _scrollToCurrent();
    }
  }

  void _scrollToCurrent({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _keys.isEmpty) return;
      final line = _keys[widget.lyrics.index.clamp(0, _keys.length - 1)];
      final target = line.currentContext?.findRenderObject();
      if (target == null || !_scroll.hasClients) return;
      // Only this list: Scrollable.ensureVisible would move the player too.
      _scroll.position.ensureVisible(
        target,
        alignment: _anchor,
        duration: jump ? Duration.zero : Motion.of(context).theme,
        curve: Motion.standard,
      );
    });
  }

  void _follow({bool jump = false}) {
    _resume?.cancel();
    setState(() => _following = true);
    _scrollToCurrent(jump: jump);
  }

  // Only real scrolling by the user sends these.
  bool _onUserScroll(UserScrollNotification notification) {
    _resume?.cancel();
    if (notification.direction == ScrollDirection.idle) {
      if (!_following) _resume = Timer(_pause, _follow);
    } else if (_following) {
      setState(() => _following = false);
    }
    return false;
  }

  @override
  void dispose() {
    _resume?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lyrics = widget.lyrics;
    return Stack(
      children: [
        FadedEdges(
          child: LayoutBuilder(
            builder: (context, constraints) =>
                NotificationListener<UserScrollNotification>(
                  onNotification: _onUserScroll,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    // Room for the first and last lines to reach the anchor.
                    padding: EdgeInsets.only(
                      top: constraints.maxHeight * _anchor,
                      bottom: constraints.maxHeight * (1 - _anchor),
                    ),
                    child: Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        for (final (i, line) in lyrics.lines.indexed)
                          _Line(
                            key: _keys[i],
                            line: line,
                            offset: lyrics.offset,
                            place: i.compareTo(lyrics.index),
                            fontSize: widget.fontSize,
                          ),
                      ],
                    ),
                  ),
                ),
          ),
        ),
        if (!_following)
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: Center(
              child: ActionChip(
                avatar: const Icon(
                  PhosphorIconsRegular.crosshairSimple,
                  size: 18,
                ),
                label: const Text('Back to current line'),
                onPressed: _follow,
              ),
            ),
          ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.line,
    required this.offset,
    required this.place,
    required this.fontSize,
  });

  final LyricLine line;
  final Duration offset;

  /// Negative: sung already. Zero: being sung. Positive: still to come.
  final int place;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = place == 0;
    // One size and weight in layout, so no line re-wraps when it becomes
    // active; only its painted size changes.
    final style = TextStyle(
      fontFamily: 'Manrope',
      fontSize: fontSize,
      height: 1.3,
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation('wght', 600)],
      color: active
          ? colors.onSurface
          : colors.onSurfaceVariant.withValues(alpha: 0.55),
    );
    final duration = Motion.of(context).normal;
    return Semantics(
      button: true,
      selected: active,
      hint: 'Play from this line',
      child: InkWell(
        onTap: () {
          final at = line.time + offset;
          context.read<PlayerBloc>().add(
            SeekRequested(at.isNegative ? Duration.zero : at),
          );
        },
        child: Padding(
          // The right side stays clear of the options button.
          padding: const EdgeInsets.fromLTRB(24, 10, 48, 10),
          child: AnimatedScale(
            scale: active ? 1 : 0.96,
            alignment: Alignment.centerLeft,
            duration: duration,
            curve: Motion.standard,
            child: AnimatedDefaultTextStyle(
              style: style,
              duration: duration,
              curve: Motion.standard,
              child: active && line.words.isNotEmpty
                  ? _Words(line: line, offset: offset)
                  : Text(line.text.isEmpty ? '♪' : line.text),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades what scrolls past the top and bottom.
class FadedEdges extends StatelessWidget {
  const FadedEdges({super.key, required this.child});

  final Widget child;

  static const _fade = 32.0;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) {
      final edge = (_fade / bounds.height).clamp(0.0, 0.5);
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [
          Colors.transparent,
          Colors.black,
          Colors.black,
          Colors.transparent,
        ],
        stops: [0, edge, 1 - edge, 1],
      ).createShader(bounds);
    },
    child: child,
  );
}

/// Colours each word as it is sung.
class _Words extends StatelessWidget {
  const _Words({required this.line, required this.offset});

  final LyricLine line;
  final Duration offset;

  @override
  Widget build(BuildContext context) {
    final sung = Theme.of(context).colorScheme.primary;
    return BlocSelector<PlayerBloc, PlayerState, int>(
      selector: (state) =>
          line.words.lastIndexWhere((w) => w.time + offset <= state.position),
      builder: (context, last) => Text.rich(
        TextSpan(
          children: [
            for (final (i, word) in line.words.indexed)
              TextSpan(
                text: word.text,
                style: i <= last ? TextStyle(color: sung) : null,
              ),
          ],
        ),
      ),
    );
  }
}
