import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/utils/format.dart';
import '../cubit/tag_batch_cubit.dart';
import '../cubit/tag_editor_cubit.dart';
import '../data/tag_repository.dart';
import 'batch_dialog.dart';

const _fields = [TagField.artist, TagField.album, TagField.genre];

/// One artist, album, genre or cover for all of [songs]. Empty boxes are left
/// as they are.
Future<void> showBatchEdit(BuildContext context, List<Song> songs) async {
  final edit = await showModalBottomSheet<(TagMap, Uint8List?)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _BatchEdit(count: songs.length),
  );
  if (edit == null || !context.mounted) return;
  final (fields, art) = edit;
  await runBatch(context, <TagChange>[
    for (final song in songs) (song: song, fields: fields, art: art),
  ]);
}

class _BatchEdit extends StatefulWidget {
  const _BatchEdit({required this.count});

  final int count;

  @override
  State<_BatchEdit> createState() => _BatchEditState();
}

class _BatchEditState extends State<_BatchEdit> {
  final _controllers = {
    for (final field in _fields) field: TextEditingController(),
  };
  Uint8List? _art;

  TagMap get _changes => {
    for (final MapEntry(key: field, value: text) in _controllers.entries)
      if (text.text.trim().isNotEmpty) field.tag: [text.text.trim()],
  };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      16,
      0,
      16,
      16 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        Text(
          'Set for ${counted(widget.count, 'song')}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (final field in _fields)
          TextField(
            controller: _controllers[field],
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: field.label,
              hintText: 'Leave as it is',
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
        Row(
          spacing: 12,
          children: [
            if (_art != null) Image.memory(_art!, width: 56, height: 56),
            TextButton.icon(
              icon: const Icon(PhosphorIconsRegular.image),
              label: const Text('Choose picture'),
              onPressed: () async {
                final art = await context.read<TagRepository>().pickImage();
                if (art != null && mounted) setState(() => _art = art);
              },
            ),
          ],
        ),
        FilledButton(
          onPressed: _changes.isEmpty && _art == null
              ? null
              : () => Navigator.pop(context, (_changes, _art)),
          child: const Text('Apply'),
        ),
      ],
    ),
  );
}
