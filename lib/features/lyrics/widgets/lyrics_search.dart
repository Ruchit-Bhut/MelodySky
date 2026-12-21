import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../cubit/lyrics_cubit.dart';
import '../data/lrclib_client.dart';

/// Search lrclib.net by hand and keep one result for [song].
Future<void> showLyricsSearch(
  BuildContext context,
  LyricsCubit cubit,
  Song song,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  backgroundColor: Theme.of(context).cardColor,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: _Search(cubit: cubit, song: song),
    ),
  ),
);

class _Search extends StatefulWidget {
  const _Search({required this.cubit, required this.song});

  final LyricsCubit cubit;
  final Song song;

  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  late final _query = TextEditingController(
    text: widget.song.artist == 'Unknown artist' || widget.song.artistFromFolder
        ? widget.song.title
        : '${widget.song.title} ${widget.song.artist}',
  );
  Future<List<LyricsMatch>>? _results;

  void _search() {
    final query = _query.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _results = widget.cubit.search(query);
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              labelText: 'Song and artist',
              helperText: 'Searches lrclib.net',
              suffixIcon: IconButton(
                tooltip: 'Search',
                icon: const Icon(PhosphorIconsRegular.magnifyingGlass),
                onPressed: _search,
              ),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<LyricsMatch>>(
            future: _results,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const ListSkeleton();
              }
              if (snapshot.hasError) {
                return const Center(
                  child: Text('Search failed. Check your connection.'),
                );
              }
              final results = snapshot.data;
              if (results == null) return const SizedBox.shrink();
              if (results.isEmpty) {
                return const Center(child: Text('No results.'));
              }
              return StaggerScope(
                step: Motion.of(context).sheetStagger,
                child: ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, i) {
                    final match = results[i];
                    final kind = match.lyrics.instrumental
                        ? 'Instrumental'
                        : match.lyrics.text!.startsWith('[')
                        ? 'Synced'
                        : 'Text';
                    return StaggerIn(
                      index: i,
                      child: ListTile(
                        title: Text(match.title, maxLines: 1),
                        subtitle: Text(
                          [
                            match.artist,
                            match.album,
                          ].where((part) => part.isNotEmpty).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text('$kind\n${formatTime(match.duration)}'),
                        onTap: () {
                          widget.cubit.choose(widget.song, match.lyrics);
                          Navigator.pop(context);
                        },
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
