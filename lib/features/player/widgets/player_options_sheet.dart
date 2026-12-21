import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/song.dart';
import '../../../core/theme/motion.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../equalizer/view/equalizer_page.dart';
import '../../library/cubit/library_cubit.dart';
import '../../memories/widgets/memory_sheets.dart';
import '../../library/view/song_list_page.dart';
import '../../playlists/widgets/add_to_playlist.dart';
import '../../practice/cubit/practice_cubit.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../../sleep_timer/widgets/sleep_timer_sheet.dart';
import '../../tags/view/fix_names_page.dart';
import '../../tags/view/tag_editor_page.dart';
import '../bloc/player_bloc.dart';

/// The menu of the playing song, or of [of] from a list, which has no player
/// settings. [pageContext] belongs to the page; the sheet's own context is gone
/// by the time an option runs.
Future<void> showPlayerOptions(
  BuildContext pageContext, {
  required ValueChanged<String> onOpenFolder,
  Song? of,
}) {
  final song = of ?? pageContext.read<PlayerBloc>().state.currentSong;
  if (song == null) return Future.value();
  final playerOptions = of == null;
  return _sheet(pageContext, (sheetContext) {
    void run(VoidCallback action) {
      Navigator.pop(sheetContext);
      action();
    }

    final folder = song.folder;
    final album = song.album;
    final path = song.path;
    return [
      _Option(
        icon: PhosphorIconsRegular.listPlus,
        label: 'Add to playlist',
        onTap: () => run(() => showAddToPlaylist(pageContext, song)),
      ),
      _Option(
        icon: PhosphorIconsRegular.note,
        label: 'Add memory',
        onTap: () => run(() => showAddMemorySheet(pageContext, song)),
      ),
      _Option(
        icon: PhosphorIconsRegular.folder,
        label: 'Go to folder',
        onTap: folder == null ? null : () => run(() => onOpenFolder(folder)),
      ),
      _Option(
        icon: PhosphorIconsRegular.vinylRecord,
        label: 'Go to album',
        onTap: album == null
            ? null
            : () => run(
                () => _openSongs(pageContext, album, (s) => s.album == album),
              ),
      ),
      _Option(
        icon: PhosphorIconsRegular.user,
        label: 'Go to artist',
        onTap: () => run(
          () => _openSongs(
            pageContext,
            song.artist,
            (s) => s.artist == song.artist,
          ),
        ),
      ),
      if (playerOptions) ...[
        _Option(
          icon: PhosphorIconsRegular.moonStars,
          label: 'Sleep timer',
          onTap: () => run(() => showSleepTimerSheet(pageContext)),
        ),
        _Option(
          icon: PhosphorIconsRegular.equalizer,
          label: 'Sound effects',
          onTap: () => run(
            () =>
                Navigator.of(pageContext)
                    .push(EqualizerPage.route(pageContext)),
          ),
        ),
        _Option(
          icon: PhosphorIconsRegular.graduationCap,
          label: pageContext.read<PracticeCubit>().state.active
              ? 'Exit practice mode'
              : 'Practice mode',
          onTap: () => run(() {
            final practice = pageContext.read<PracticeCubit>();
            practice.state.active ? practice.exit() : practice.enter();
          }),
        ),
        _Option(
          icon: PhosphorIconsRegular.gauge,
          label: 'Playback speed',
          onTap: () => run(() => _speed(pageContext)),
        ),
      ],
      _Option(
        icon: PhosphorIconsRegular.pencilSimple,
        label: 'Edit info',
        onTap: () => run(
          () => Navigator.of(pageContext).push(TagEditorPage.route(song)),
        ),
      ),
      if (!playerOptions)
        _Option(
          icon: PhosphorIconsRegular.listChecks,
          label: 'Select songs to edit',
          onTap: () => run(
            () => Navigator.of(pageContext).push(
              FixNamesPage.route(
                pageContext,
                title: 'Edit songs',
                select: (songs) => folder == null
                    ? songs
                    : songs.where((s) => s.folder == folder).toList(),
                checked: {song.id},
              ),
            ),
          ),
        ),
      _Option(
        icon: PhosphorIconsRegular.info,
        label: 'Song info',
        onTap: () => run(() => _info(pageContext, song)),
      ),
      _Option(
        icon: PhosphorIconsRegular.shareNetwork,
        label: 'Share file',
        onTap: path == null ? null : () => run(() => _share(pageContext, path)),
      ),
      _Option(
        icon: PhosphorIconsRegular.folderDashed,
        label: 'Hide this folder',
        onTap: folder == null
            ? null
            : () => run(() {
                pageContext.read<SettingsCubit>().addExcludedFolder(folder);
                ScaffoldMessenger.of(pageContext).showSnackBar(
                  SnackBar(content: Text('Hidden "${folderName(folder)}"')),
                );
              }),
      ),
    ];
  });
}

/// The menu a long press on a song opens, from any list.
Future<void> showSongMenu(BuildContext context, Song song) {
  final nav = context.read<NavCubit>();
  final navigator = Navigator.of(context);
  return showPlayerOptions(
    context,
    of: song,
    onOpenFolder: (folder) {
      // The folder lives in a tab, under whatever page is open.
      navigator.popUntil((route) => route.isFirst);
      nav.openFolder(folder);
    },
  );
}

Future<void> _sheet(
  BuildContext context,
  List<Widget> Function(BuildContext sheetContext) items,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Theme.of(context).cardColor,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (sheetContext) => SafeArea(
    child: SingleChildScrollView(
      child: StaggerScope(
        step: Motion.of(sheetContext).sheetStagger,
        child: Column(
          mainAxisSize: .min,
          children: [
            for (final (i, item) in items(sheetContext).indexed)
              StaggerIn(index: i, child: item),
          ],
        ),
      ),
    ),
  ),
);

class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    enabled: onTap != null,
    onTap: onTap,
  );
}

void _openSongs(
  BuildContext context,
  String title,
  bool Function(Song song) where,
) {
  context.read<LibraryCubit>().load();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SongListPage(
        title: title,
        select: (songs) => songs.where(where).toList(),
      ),
    ),
  );
}

void _speed(BuildContext context) {
  final settings = context.read<SettingsCubit>();
  _sheet(context, (sheetContext) {
    return [
      for (final speed in [0.75, 1.0, 1.25, 1.5])
        ListTile(
          title: Text('${speed}x'),
          selected: settings.state.playbackSpeed == speed,
          trailing: settings.state.playbackSpeed == speed
              ? const Icon(PhosphorIconsRegular.check)
              : null,
          onTap: () {
            settings.setPlaybackSpeed(speed);
            Navigator.pop(sheetContext);
          },
        ),
    ];
  });
}

void _info(BuildContext context, Song song) {
  const unknown = 'Not available';
  final size = song.sizeBytes;
  final bitrate = song.bitrate;
  showMotionDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Song info'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            for (final (label, value) in [
              ('Path', song.path ?? unknown),
              (
                'Size',
                size == null
                    ? unknown
                    : '${(size / (1024 * 1024)).toStringAsFixed(1)} MB',
              ),
              ('Format', song.mimeType ?? unknown),
              (
                'Bitrate',
                bitrate == null ? unknown : '${bitrate ~/ 1000} kbps',
              ),
            ]) ...[
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              SelectableText(value),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Future<void> _share(BuildContext context, String path) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not share this file.')),
    );
  }
}
