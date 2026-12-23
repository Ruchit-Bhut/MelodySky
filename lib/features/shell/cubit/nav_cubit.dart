import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_bloc/flutter_bloc.dart';

import 'nav_state.dart';

class NavCubit extends Cubit<NavState> {
  NavCubit() : super(const NavState());

  static const foldersTab = 1;
  static const settingsTab = 4;

  void openFolder(String folder) => emit(
    state.copyWith(
      currentIndex: foldersTab,
      isBarVisible: true,
      openFolder: () => folder,
      // Opened from the Folders tab itself: back goes to its list.
      folderFrom: () => state.currentIndex == foldersTab
          ? state.folderFrom
          : state.currentIndex,
    ),
  );

  /// Back from a folder: to the tab it was opened from, else to the list.
  void closeFolder() => emit(
    state.copyWith(
      currentIndex: state.folderFrom,
      openFolder: () => null,
      folderFrom: () => null,
    ),
  );

  /// The system back button: out of a folder, then to Home, then out of the app.
  /// False when there is nothing left to go back to.
  bool back() {
    if (state.openFolder != null) {
      closeFolder();
      return true;
    }
    if (state.currentIndex != 0) {
      selectTab(0);
      return true;
    }
    return false;
  }

  /// One tab to the right (1) or left (-1); the ends stay put.
  void step(int by) {
    final next = state.currentIndex + by;
    if (next >= 0 && next <= settingsTab) selectTab(next);
  }

  void selectTab(int index) {
    emit(
      state.copyWith(
        currentIndex: index,
        isBarVisible: true,
        // Tapping Folders again goes back to the folder list.
        openFolder: index == foldersTab && state.currentIndex == foldersTab
            ? () => null
            : null,
        // Picking a tab by hand forgets where a folder came from.
        folderFrom: () => null,
        scrollToTopTick: index == state.currentIndex
            ? state.scrollToTopTick + 1
            : null,
      ),
    );
  }

  void onScrollDirection(ScrollDirection direction) {
    if (direction == ScrollDirection.idle) return;
    // Cubit already skips a state equal to the current one.
    emit(state.copyWith(isBarVisible: direction == ScrollDirection.forward));
  }

  void showBar() => emit(state.copyWith(isBarVisible: true));
}
