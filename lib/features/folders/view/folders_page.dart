import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/theme/motion.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/collapsing_search_app_bar.dart';
import '../../../core/widgets/expand_from_rect_route.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/tab_app_bar.dart';
import '../../library/cubit/library_cubit.dart';
import '../../library/cubit/library_state.dart';
import '../../library/widgets/song_list.dart';
import '../../search/data/search_scope.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../../shell/cubit/nav_state.dart';
import '../../shell/widgets/tab_scroll_controller.dart';
import '../../tags/view/fix_names_page.dart';
import '../../tags/widgets/batch_dialog.dart';
import '../../wifi_transfer/view/wifi_transfer_page.dart';

class FoldersPage extends StatelessWidget {
  const FoldersPage({super.key, required this.index});

  final int index;

  Future<void> _confirmHide(BuildContext context, String folder) async {
    final settings = context.read<SettingsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    HapticFeedback.mediumImpact();
    final hide = await showMotionDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hide "${folderName(folder)}"?'),
        content: const Text(
          'Its songs are left out. You can bring it back in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hide'),
          ),
        ],
      ),
    );
    if (hide != true) return;
    settings.addExcludedFolder(folder);
    messenger.showSnackBar(
      SnackBar(content: Text('Hidden "${folderName(folder)}"')),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Scans on the first visit, so the app does not ask for access at launch.
    return BlocListener<NavCubit, NavState>(
      listenWhen: (previous, current) =>
          previous.currentIndex != current.currentIndex &&
          current.currentIndex == index,
      listener: (context, _) {
        final library = context.read<LibraryCubit>();
        if (library.state.status != LibraryStatus.loaded) library.load();
      },
      child: BlocSelector<NavCubit, NavState, ({String? folder, bool active})>(
        selector: (state) =>
            (folder: state.openFolder, active: state.currentIndex == index),
        builder: (context, open) => PopScope(
          // Back leaves the folder first, but only while this tab is showing.
          canPop: open.folder == null || !open.active,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) context.read<NavCubit>().closeFolder();
          },
          child: _FolderTransform(folder: open.folder, list: _folderList),
        ),
      ),
    );
  }

  Widget _folderList(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BlocBuilder<LibraryCubit, LibraryState>(
        builder: (context, state) {
          final folders = state.folders.entries.toList()
            ..sort(
              (a, b) =>
                  folderName(a.key)
                      .toLowerCase()
                      .compareTo(folderName(b.key).toLowerCase()),
            );
          final songs = folders.fold(0, (total, f) => total + f.value);
          return TabScrollController(
            index: index,
            snap: CollapsingSearchAppBar.collapseRange(context),
            builder: (context, controller) => StaggerScope(
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  CollapsingSearchAppBar(
                    title: 'Folders',
                    hint: 'Search folders',
                    scope: SearchScope.folders,
                    subtitle: folders.isEmpty
                        ? 'Your music folders'
                        : '${counted(folders.length, 'folder')} · '
                              '${counted(songs, 'song')}',
                    icon: PhosphorIconsRegular.folder,
                    actions: [
                      PopupMenuButton<VoidCallback>(
                        tooltip: 'Folder options',
                        onSelected: (action) => action(),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: () => Navigator.of(context).push(
                              WifiTransferPage.route(context.read<NavCubit>()),
                            ),
                            child: const Text('Wi-Fi transfer'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (folders.isEmpty)
                    SliverFillRemaining(child: _EmptyFolders(state: state))
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(
                        bottom: kFloatingNavBarSpace,
                      ),
                      sliver: SliverList.builder(
                        itemCount: folders.length,
                        itemBuilder: (context, i) {
                          final MapEntry(key: folder, value: count) =
                              folders[i];
                          return StaggerIn(
                            key: ValueKey(folder),
                            index: i,
                            child: PressScale(
                              child: Builder(
                                builder: (row) => ListTile(
                                  leading: const Icon(
                                    PhosphorIconsRegular.folder,
                                  ),
                                  title: Text(folderName(folder)),
                                  subtitle: Text(counted(count, 'song')),
                                  trailing: PopupMenuButton<VoidCallback>(
                                    tooltip: 'More for ${folderName(folder)}',
                                    onSelected: (action) => action(),
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                        value: () => Navigator.of(context).push(
                                          FixNamesPage.route(
                                            context,
                                            title: 'Fix names',
                                            select: (songs) => songs
                                                .where(
                                                  (s) => s.folder == folder,
                                                )
                                                .toList(),
                                          ),
                                        ),
                                        child: const Text(
                                          'Fix names in this folder',
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: () =>
                                            useFolderImage(context, folder),
                                        child: const Text('Use folder image'),
                                      ),
                                      PopupMenuItem(
                                        value: () =>
                                            _confirmHide(context, folder),
                                        child: const Text('Hide folder'),
                                      ),
                                    ],
                                  ),
                                  onTap: () {
                                    _FolderTransform.from(row, folder);
                                    context.read<NavCubit>().openFolder(folder);
                                  },
                                  onLongPress: () =>
                                      _confirmHide(context, folder),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The folder list, with the open folder growing out of the tapped row. It
/// stays inside the tab, under the navigation bar.
class _FolderTransform extends StatefulWidget {
  const _FolderTransform({required this.folder, required this.list});

  final String? folder;
  final Widget Function(BuildContext context) list;

  /// Remembers the row a folder is about to be opened from.
  static void from(BuildContext row, String folder) => row
      .findAncestorStateOfType<_FolderTransformState>()
      ?._remember(row, folder);

  @override
  State<_FolderTransform> createState() => _FolderTransformState();
}

class _FolderTransformState extends State<_FolderTransform> {
  Rect? _row;
  String? _rowFolder;

  /// The folder last shown, so it can shrink back after it closes.
  String? _last;

  void _remember(BuildContext row, String folder) {
    final rect = globalRectOf(row);
    final page = globalRectOf(context);
    if (rect == null || page == null) return;
    _row = rect.shift(-page.topLeft);
    _rowFolder = folder;
  }

  @override
  Widget build(BuildContext context) {
    final folder = widget.folder;
    if (folder != null) _last = folder;
    // Opened from elsewhere, such as Home or the player: it only fades.
    final from = _last == _rowFolder ? _row : null;
    return LayoutBuilder(
      builder: (context, box) => AnimatedSwitcher(
        duration: Motion.of(context).emphasized,
        // The open folder is always the upper layer, coming and going.
        layoutBuilder: (current, previous) {
          final layers = [...previous, ?current];
          return Stack(
            fit: StackFit.expand,
            children: [
              ...layers.where((w) => w.key == const ValueKey<String?>(null)),
              ...layers.where((w) => w.key != const ValueKey<String?>(null)),
            ],
          );
        },
        transitionBuilder: (child, animation) {
          if (child.key == const ValueKey<String?>(null)) {
            return KeyedSubtree(key: child.key, child: child);
          }
          final full = Offset.zero & box.biggest;
          return AnimatedBuilder(
            key: child.key,
            animation: animation,
            builder: (context, child) {
              final t = Motion.emphasizedCurve.transform(animation.value);
              return ClipRect(
                clipper: _RectClipper(
                  from == null ? full : Rect.lerp(from, full, t)!,
                ),
                child: Opacity(
                  opacity: (animation.value * 2).clamp(0.0, 1.0),
                  child: child,
                ),
              );
            },
            child: child,
          );
        },
        child: KeyedSubtree(
          key: ValueKey<String?>(folder),
          child: folder == null
              ? widget.list(context)
              : _FolderSongs(folder: folder),
        ),
      ),
    );
  }
}

class _RectClipper extends CustomClipper<Rect> {
  const _RectClipper(this.rect);

  final Rect rect;

  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_RectClipper oldClipper) => oldClipper.rect != rect;
}

class _FolderSongs extends StatelessWidget {
  const _FolderSongs({required this.folder});

  final String folder;

  @override
  Widget build(BuildContext context) {
    // Opaque: it covers the list while the folder opens.
    return Scaffold(
      body: BlocBuilder<LibraryCubit, LibraryState>(
        builder: (context, state) {
          final songs = [
            for (final song in state.songs)
              if (song.folder == folder) song,
          ];
          final header = TabAppBar(
            title: folderName(folder),
            subtitle: counted(songs.length, 'song'),
            icon: PhosphorIconsRegular.folderOpen,
            leading: IconButton(
              tooltip: 'Back to folders',
              icon: const Icon(PhosphorIconsRegular.arrowLeft),
              onPressed: context.read<NavCubit>().closeFolder,
            ),
          );
          if (state.status == LibraryStatus.loading) {
            return CustomScrollView(
              slivers: [
                header,
                const SliverFillRemaining(child: ListSkeleton()),
              ],
            );
          }
          return SongList(
            header: header,
            songs: songs,
            padding: const EdgeInsets.only(bottom: kFloatingNavBarSpace),
          );
        },
      ),
    );
  }
}

class _EmptyFolders extends StatelessWidget {
  const _EmptyFolders({required this.state});

  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    if (state.status == LibraryStatus.loading) {
      return const ListSkeleton();
    }
    final message = switch (state.status) {
      LibraryStatus.failed => state.errorMessage!,
      LibraryStatus.loaded when state.songs.isNotEmpty =>
        'This phone keeps music in one library, without folders.',
      LibraryStatus.loaded => 'No songs found on this phone.',
      _ => 'See the folders that hold your music.',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 32, 32, kFloatingNavBarSpace),
        child: Column(
          mainAxisSize: .min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: context.read<LibraryCubit>().load,
              child: const Text('Scan for music'),
            ),
          ],
        ),
      ),
    );
  }
}
