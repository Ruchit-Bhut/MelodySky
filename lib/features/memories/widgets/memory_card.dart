import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../cubit/memories_cubit.dart';
import '../models/memory.dart';

String memoryDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// One memory: photo, note, and when and where.
class MemoryCard extends StatelessWidget {
  const MemoryCard({super.key, required this.memory, this.onDelete});

  final Memory memory;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final File? photo = context.read<MemoriesCubit>().photoOf(memory);
    final details = [memoryDate(memory.when), ?memory.place].join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          if (photo != null && photo.existsSync())
            Image.file(
              photo,
              height: 180,
              fit: BoxFit.cover,
              cacheHeight: 360,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              crossAxisAlignment: .start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      Text(memory.note),
                      const SizedBox(height: 6),
                      Text(
                        '${memory.songTitle} · ${memory.songArtist}',
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(details, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete memory',
                    icon: const Icon(PhosphorIconsRegular.trash),
                    onPressed: onDelete,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
