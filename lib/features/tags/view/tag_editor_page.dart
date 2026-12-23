import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/static_record.dart';
import '../../library/cubit/library_cubit.dart';
import '../cubit/tag_editor_cubit.dart';
import '../data/tag_repository.dart';
import '../widgets/batch_dialog.dart';

/// "Edit info" for one song.
class TagEditorPage extends StatelessWidget {
  const TagEditorPage({super.key});

  static Route<void> route(Song song) => MaterialPageRoute<void>(
    builder: (_) => BlocProvider(
      create: (context) => TagEditorCubit(
        context.read<TagRepository>(),
        context.read<MusicRepository>(),
        context.read<LibraryCubit>(),
        song,
      )..load(),
      child: const TagEditorPage(),
    ),
  );

  Future<void> _leave(BuildContext context) async {
    final discard = await showMotionDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard your changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TagEditorCubit, TagEditorState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status == TagEditorStatus.saved) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Song info saved')));
          Navigator.pop(context);
        } else if (state.status == TagEditorStatus.error && state.loaded) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message!)));
        }
      },
      builder: (context, state) {
        final cubit = context.read<TagEditorCubit>();
        final saving = state.status == TagEditorStatus.saving;
        final busy = saving || state.status == TagEditorStatus.saved;
        return PopScope(
          canPop: busy ? !saving : !state.changed,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !saving) _leave(context);
          },
          child: GlowPage(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                title: const Text('Edit info'),
                actions: [
                  TextButton(
                    onPressed: saving ? null : Navigator.of(context).maybePop,
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed:
                        !busy && state.loaded && state.changed && state.valid
                        ? cubit.save
                        : null,
                    child: const Text('Save'),
                  ),
                ],
                bottom: saving
                    ? const PreferredSize(
                        preferredSize: Size.fromHeight(4),
                        child: LinearProgressIndicator(),
                      )
                    : null,
              ),
              body: !state.loaded
                  ? Center(
                      child: state.status == TagEditorStatus.error
                          ? Padding(
                              padding: const EdgeInsets.all(32),
                              child: Text(
                                state.message!,
                                textAlign: TextAlign.center,
                              ),
                            )
                          : const CircularProgressIndicator(),
                    )
                  : _Form(state: state, enabled: !busy),
            ),
          ),
        );
      },
    );
  }
}

class _Form extends StatelessWidget {
  const _Form({required this.state, required this.enabled});

  final TagEditorState state;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TagEditorCubit>();
    final theme = Theme.of(context);
    final folder = cubit.song.folder;
    final title = state.values[TagField.title]!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: StaticRecord(
            diameter: 180,
            title: title.isEmpty ? cubit.song.title : title,
            artwork: state.art,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title.isEmpty ? cubit.song.title : title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            TextButton.icon(
              icon: const Icon(PhosphorIconsRegular.image),
              label: const Text('Choose picture'),
              onPressed: enabled ? cubit.pickArt : null,
            ),
            if (state.art != null)
              TextButton.icon(
                icon: const Icon(PhosphorIconsRegular.trash),
                label: const Text('Remove'),
                onPressed: enabled ? cubit.removeArt : null,
              )
            else if (folder != null && !state.changed)
              TextButton.icon(
                icon: const Icon(PhosphorIconsRegular.folder),
                label: const Text('Use folder image'),
                onPressed: enabled
                    ? () async {
                        await useFolderImage(context, folder);
                        if (!cubit.isClosed) await cubit.load();
                      }
                    : null,
              ),
          ],
        ),
        for (final field in TagField.values)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextFormField(
              // A new key after a reload shows the file's values again.
              key: ValueKey((field, state.original[field])),
              initialValue: state.values[field],
              enabled: enabled,
              keyboardType: field == TagField.year || field == TagField.track
                  ? TextInputType.number
                  : TextInputType.text,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: field.label,
                border: const OutlineInputBorder(),
                errorText: state.values[field] == state.original[field]
                    ? null
                    : field.problem(state.values[field]!),
              ),
              onChanged: (value) => cubit.change(field, value),
            ),
          ),
      ],
    );
  }
}
