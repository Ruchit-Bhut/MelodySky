import 'package:equatable/equatable.dart';

class NavState extends Equatable {
  const NavState({
    this.currentIndex = 0,
    this.isBarVisible = true,
    this.scrollToTopTick = 0,
    this.openFolder,
  });

  final int currentIndex;
  final bool isBarVisible;
  final int scrollToTopTick;

  /// The folder shown inside the Folders tab, or null for the folder list.
  final String? openFolder;

  NavState copyWith({
    int? currentIndex,
    bool? isBarVisible,
    int? scrollToTopTick,
    String? Function()? openFolder,
  }) => NavState(
    currentIndex: currentIndex ?? this.currentIndex,
    isBarVisible: isBarVisible ?? this.isBarVisible,
    scrollToTopTick: scrollToTopTick ?? this.scrollToTopTick,
    openFolder: openFolder == null ? this.openFolder : openFolder(),
  );

  @override
  List<Object?> get props => [
    currentIndex,
    isBarVisible,
    scrollToTopTick,
    openFolder,
  ];
}
