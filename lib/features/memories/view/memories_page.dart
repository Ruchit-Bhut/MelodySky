import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../cubit/memories_cubit.dart';
import '../widgets/memory_card.dart';

/// Every memory, newest first, searchable.
class MemoriesPage extends StatefulWidget {
  const MemoriesPage({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const MemoriesPage());

  @override
  State<MemoriesPage> createState() => _MemoriesPageState();
}

class _MemoriesPageState extends State<MemoriesPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) => GlowPage(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Memories')),
      body: BlocBuilder<MemoriesCubit, MemoriesState>(
        builder: (context, state) {
          final q = _query.toLowerCase();
          final shown = [
            for (final m in state.memories)
              if ('${m.note} ${m.songTitle} ${m.songArtist} ${m.place ?? ''}'
                  .toLowerCase()
                  .contains(q))
                m,
          ];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(PhosphorIconsRegular.magnifyingGlass),
                  hintText: 'Search memories',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 8),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    state.memories.isEmpty
                        ? 'No memories yet. Add one from a song\'s menu.'
                        : 'Nothing matches.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final m in shown)
                MemoryCard(
                  memory: m,
                  onDelete: () => context.read<MemoriesCubit>().delete(m),
                ),
            ],
          );
        },
      ),
    ),
  );
}
