import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:melodysky/features/shell/cubit/nav_cubit.dart';
import 'package:melodysky/features/shell/cubit/nav_state.dart';

void main() {
  blocTest<NavCubit, NavState>(
    'selecting a tab changes the index',
    build: NavCubit.new,
    act: (cubit) => cubit.selectTab(2),
    expect: () => const [NavState(currentIndex: 2)],
  );

  blocTest<NavCubit, NavState>(
    're-tapping the same tab asks for scroll to top',
    build: NavCubit.new,
    act: (cubit) => cubit
      ..selectTab(0)
      ..selectTab(0),
    expect: () => const [
      NavState(scrollToTopTick: 1),
      NavState(scrollToTopTick: 2),
    ],
  );

  blocTest<NavCubit, NavState>(
    'scrolling hides and shows the bar, emitting only on change',
    build: NavCubit.new,
    act: (cubit) => cubit
      ..onScrollDirection(ScrollDirection.reverse)
      ..onScrollDirection(ScrollDirection.reverse)
      ..onScrollDirection(ScrollDirection.idle)
      ..onScrollDirection(ScrollDirection.forward),
    expect: () => const [NavState(isBarVisible: false), NavState()],
  );

  blocTest<NavCubit, NavState>(
    'showBar forces the bar visible',
    build: NavCubit.new,
    seed: () => const NavState(isBarVisible: false),
    act: (cubit) => cubit.showBar(),
    expect: () => const [NavState()],
  );
}
