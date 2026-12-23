import 'package:flutter_test/flutter_test.dart';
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

  test('back from a folder returns to the tab it was opened from', () {
    final cubit = NavCubit()..openFolder('/Music/Rock'); // from Home
    expect(cubit.state.currentIndex, NavCubit.foldersTab);
    expect(cubit.state.openFolder, '/Music/Rock');
    expect(cubit.back(), isTrue);
    expect(cubit.state.currentIndex, 0);
    expect(cubit.state.openFolder, isNull);
  });

  test('a folder opened inside Folders goes back to the folder list', () {
    final cubit = NavCubit()
      ..selectTab(NavCubit.foldersTab)
      ..openFolder('/Music/Rock');
    cubit.back();
    expect(cubit.state.currentIndex, NavCubit.foldersTab);
    expect(cubit.state.openFolder, isNull);
  });

  test('back goes to Home, then lets the app close', () {
    final cubit = NavCubit()..selectTab(3);
    expect(cubit.back(), isTrue);
    expect(cubit.state.currentIndex, 0);
    expect(cubit.back(), isFalse);
  });

  test('choosing a tab by hand forgets where a folder came from', () {
    final cubit = NavCubit()
      ..selectTab(2)
      ..openFolder('/a')
      ..selectTab(NavCubit.foldersTab) // taps Folders: list
      ..openFolder('/b');
    cubit.back();
    expect(cubit.state.currentIndex, NavCubit.foldersTab);
  });
}
