import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/models/song.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/skeletons.dart';
import '../cubit/library_cubit.dart';
import '../cubit/library_state.dart';
import '../widgets/song_list.dart';

/// Some of the library's songs, such as one album or artist.
class SongListPage extends StatelessWidget {
  const SongListPage({super.key, required this.title, required this.select});

  final String title;
  final List<Song> Function(List<Song> library) select;

  @override
  Widget build(BuildContext context) {
    return GlowPage(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(title)),
        body: BlocBuilder<LibraryCubit, LibraryState>(
          builder: (context, state) => AnimatedSwitcher(
            duration: Motion.of(context).normal,
            child: state.status == LibraryStatus.loading
                ? const ListSkeleton()
                : SongList(songs: select(state.songs)),
          ),
        ),
      ),
    );
  }
}
