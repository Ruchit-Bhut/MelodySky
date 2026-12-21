import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/motion.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../cubit/nav_cubit.dart';
import '../cubit/nav_state.dart';

/// Gives a tab a scroll controller that returns to the top on a second tap.
class TabScrollController extends StatefulWidget {
  const TabScrollController({
    super.key,
    required this.index,
    required this.builder,
    this.snap,
  });

  final int index;

  /// The scroll distance that collapses the header. A scroll that stops part
  /// way is carried on to the nearer end.
  final double? snap;
  final Widget Function(BuildContext context, ScrollController controller)
  builder;

  @override
  State<TabScrollController> createState() => _TabScrollControllerState();
}

class _TabScrollControllerState extends State<TabScrollController> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _scrollTo(double offset) {
    final duration = Motion.of(context).normal;
    // An animation cannot take no time.
    if (duration == Duration.zero) {
      _controller.jumpTo(offset);
    } else {
      _controller.animateTo(offset, duration: duration, curve: Motion.standard);
    }
  }

  bool _onScrollEnd(ScrollEndNotification notification) {
    final snap = widget.snap;
    if (snap == null || notification.depth != 0) return false;
    final ScrollMetrics(:pixels, :maxScrollExtent) = notification.metrics;
    if (pixels <= 0.5 || pixels >= snap - 0.5) return false;
    double target = pixels < snap / 2 ? 0 : snap;
    if (maxScrollExtent < snap) {
      // shortcut: a list this short cannot collapse the header. It opens again
      // unless that would hide rows, and only then stays half way.
      if (maxScrollExtent > kFloatingNavBarSpace) return false;
      target = 0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.hasClients) _scrollTo(target);
    });
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<NavCubit, NavState>(
      listenWhen: (previous, current) =>
          previous.scrollToTopTick != current.scrollToTopTick &&
          current.currentIndex == widget.index,
      listener: (context, _) {
        if (_controller.hasClients) _scrollTo(0);
      },
      child: NotificationListener<ScrollEndNotification>(
        onNotification: _onScrollEnd,
        child: widget.builder(context, _controller),
      ),
    );
  }
}
