import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/repositories/music_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../history/data/play_history.dart';
import '../cubit/wrapped_cubit.dart';
import '../models/wrapped_period.dart';
import '../widgets/wrapped_cards.dart';

/// The story: tap right or left, hold to pause, swipe down to close.
class WrappedPage extends StatelessWidget {
  const WrappedPage({super.key});

  static Route<void> route(WrappedPeriod period) => MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => BlocProvider(
      create: (context) => WrappedCubit(
        context.read<MusicRepository>(),
        context.read<PlayHistory>(),
        period,
      )..load(),
      child: const WrappedPage(),
    ),
  );

  @override
  Widget build(BuildContext context) => BlocBuilder<WrappedCubit, WrappedState>(
    builder: (context, state) => switch (state) {
      WrappedLoading() => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      WrappedTooLittle() => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Not enough listening yet')),
      ),
      final WrappedReady data => _Story(
        cards: wrappedCards(data, context.read<WrappedCubit>().period),
      ),
    },
  );
}

class _Story extends StatefulWidget {
  const _Story({required this.cards});

  final List<WrappedCard> cards;

  @override
  State<_Story> createState() => _StoryState();
}

class _StoryState extends State<_Story> with SingleTickerProviderStateMixin {
  static const _cardTime = Duration(seconds: 6);

  /// A shorter press is a tap; a longer one only paused.
  static const _tap = Duration(milliseconds: 250);

  late final _progress = AnimationController(vsync: this, duration: _cardTime)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && !_last) _show(_index + 1);
    });
  final _boundary = GlobalKey();
  int _index = 0;
  Duration _pressedAt = Duration.zero;
  Offset _pressedWhere = Offset.zero;
  bool _sharing = false;

  bool get _last => _index == widget.cards.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resume();
  }

  // With a screen reader, cards wait to be moved on by hand.
  void _resume() {
    if (MediaQuery.accessibleNavigationOf(context)) {
      _progress.stop();
    } else {
      _progress.forward();
    }
  }

  void _show(int index) {
    if (index < 0 || index >= widget.cards.length) return _resume();
    setState(() => _index = index);
    _progress.value = 0;
    _resume();
  }

  Future<void> _share(BuildContext button) async {
    if (_sharing) return;
    _sharing = true;
    _progress.stop();
    final messenger = ScaffoldMessenger.of(context);
    final box = button.findRenderObject()! as RenderBox;
    // iPads anchor the share sheet to the button.
    final origin = box.localToGlobal(Offset.zero) & box.size;
    try {
      final card =
          _boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await card.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(png!.buffer.asUint8List(), mimeType: 'image/png'),
          ],
          fileNameOverrides: const ['melodysky_wrapped.png'],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not share this card.')),
      );
    } finally {
      _sharing = false;
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.cards[_index];
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: card.background,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                label: 'Card ${_index + 1} of ${widget.cards.length}',
                onIncrease: () => _show(_index + 1),
                onDecrease: () => _show(_index - 1),
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) {
                    _pressedAt = event.timeStamp;
                    _pressedWhere = event.position;
                    _progress.stop();
                  },
                  onPointerCancel: (_) => _resume(),
                  onPointerUp: (event) {
                    final moved = event.position - _pressedWhere;
                    if (moved.dy > 80 && moved.dy > moved.dx.abs()) {
                      Navigator.pop(context);
                      return;
                    }
                    if (event.timeStamp - _pressedAt > _tap) return _resume();
                    _show(
                      event.position.dx < width / 3 ? _index - 1 : _index + 1,
                    );
                  },
                  child: Center(
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: _boundary,
                        // Keyed, so each card starts its own animations.
                        child: WrappedCardView(
                          key: ValueKey(_index),
                          card: card,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: Column(
                crossAxisAlignment: .end,
                children: [
                  Row(
                    spacing: 4,
                    children: [
                      for (var i = 0; i < widget.cards.length; i++)
                        Expanded(
                          child: AnimatedBuilder(
                            animation: _progress,
                            builder: (context, _) => LinearProgressIndicator(
                              value: i < _index
                                  ? 1
                                  : i > _index
                                  ? 0
                                  : _progress.value,
                              minHeight: 3,
                              color: card.text,
                              backgroundColor: card.text.withValues(alpha: 0.3),
                            ),
                          ),
                        ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Close',
                    color: card.text,
                    icon: const Icon(PhosphorIconsRegular.x),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            if (_last)
              Positioned(
                right: 16,
                bottom: 16,
                child: Builder(
                  builder: (button) => FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lightPrimary,
                      foregroundColor: AppColors.lightTextPrimary,
                    ),
                    icon: const Icon(PhosphorIconsRegular.shareNetwork),
                    label: const Text('Share'),
                    onPressed: () => _share(button),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
