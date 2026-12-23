import 'package:equatable/equatable.dart';

class NavState extends Equatable {
  const NavState({
    this.currentIndex = 0,
    this.isBarVisible = true,
    this.scrollToTopTick = 0,
    this.openFolder,
    this.folderFrom,
  });

  final int currentIndex;
  final bool isBarVisible;
  final int scrollToTopTick;

  /// The folder shown inside the Folders tab, or null for the folder list.
  final String? openFolder;

  /// The tab the open folder was opened from, so back returns there.
  final int? folderFrom;

  NavState copyWith({
    int? currentIndex,
    bool? isBarVisible,
    int? scrollToTopTick,
    String? Function()? openFolder,
    int? Function()? folderFrom,
  }) => NavState(
    currentIndex: currentIndex ?? this.currentIndex,
    isBarVisible: isBarVisible ?? this.isBarVisible,
    scrollToTopTick: scrollToTopTick ?? this.scrollToTopTick,
    openFolder: openFolder == null ? this.openFolder : openFolder(),
    folderFrom: folderFrom == null ? this.folderFrom : folderFrom(),
  );

  @override
  List<Object?> get props => [
    currentIndex,
    isBarVisible,
    scrollToTopTick,
    openFolder,
    folderFrom,
  ];
}
