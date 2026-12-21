import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../cubit/memories_cubit.dart';
import '../models/memory.dart';
import 'memory_card.dart';

/// Opens the memories of [songId] as cards.
Future<void> showMemoriesSheet(BuildContext context, String songId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: context.read<MemoriesCubit>(),
        child: _MemoriesSheet(songId: songId),
      ),
    );

/// Opens one memory as a card, from Home.
Future<void> showMemorySheet(BuildContext context, Memory memory) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: context.read<MemoriesCubit>(),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(child: MemoryCard(memory: memory)),
          ),
        ),
      ),
    );

class _MemoriesSheet extends StatelessWidget {
  const _MemoriesSheet({required this.songId});

  final String songId;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: BlocBuilder<MemoriesCubit, MemoriesState>(
      builder: (context, state) {
        final memories = state.forSong(songId);
        if (memories.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Text('No memories for this song.'),
          );
        }
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            for (final m in memories)
              MemoryCard(
                memory: m,
                onDelete: () => context.read<MemoriesCubit>().delete(m),
              ),
          ],
        );
      },
    ),
  );
}

/// A note of up to 500 characters, with an optional photo, date and place.
Future<void> showAddMemorySheet(BuildContext context, Song song) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: context.read<MemoriesCubit>(),
        child: _AddMemory(song: song),
      ),
    );

class _AddMemory extends StatefulWidget {
  const _AddMemory({required this.song});

  final Song song;

  @override
  State<_AddMemory> createState() => _AddMemoryState();
}

class _AddMemoryState extends State<_AddMemory> {
  final _note = TextEditingController();
  final _place = TextEditingController();
  File? _photo;
  DateTime? _date;

  @override
  void dispose() {
    _note.dispose();
    _place.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
      );
      if (picked != null && mounted) setState(() => _photo = File(picked.path));
    } on Object {
      // No photo is better than a failed memory.
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(1970),
      lastDate: now,
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  Future<void> _save() async {
    final saved = await context.read<MemoriesCubit>().add(
      widget.song,
      note: _note.text,
      date: _date,
      place: _place.text,
      photo: _photo,
    );
    if (saved != null && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: .stretch,
        children: [
          Text(
            'Memory of ${widget.song.title}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLength: Memory.maxNote,
            maxLines: 4,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'What do you remember?',
            ),
          ),
          TextField(
            controller: _place,
            decoration: const InputDecoration(hintText: 'Place (optional)'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(PhosphorIconsRegular.calendarBlank),
                label: Text(_date == null ? 'Date' : memoryDate(_date!)),
              ),
              OutlinedButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(PhosphorIconsRegular.image),
                label: Text(_photo == null ? 'Photo' : 'Photo added'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: _note,
            builder: (context, _) => FilledButton(
              onPressed: _note.text.trim().isEmpty ? null : _save,
              child: const Text('Save memory'),
            ),
          ),
        ],
      ),
    ),
  );
}
