import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/format.dart';
import '../../player/bloc/player_bloc.dart';
import '../cubit/practice_cubit.dart';
import '../../../core/widgets/squash_switch.dart';

/// Under the seek bar while practice mode is on.
class PracticePanel extends StatelessWidget {
  const PracticePanel({super.key});

  Future<String?> _askName(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save loop'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(hintText: 'Chorus'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = context.select((PracticeCubit c) => c.state.active);
    if (!active) return const SizedBox.shrink();
    final cubit = context.read<PracticeCubit>();
    final player = context.read<PlayerBloc>();
    final theme = Theme.of(context);
    return ConstrainedBox(
      // Scrolls, so a short landscape screen keeps its controls.
      constraints: BoxConstraints(
        maxHeight: (MediaQuery.sizeOf(context).height * 0.3).clamp(0, 230),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: BlocBuilder<PracticeCubit, PracticeState>(
          builder: (context, s) => Column(
            crossAxisAlignment: .start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => cubit.setA(player.state.position),
                    child: Text('A ${s.a == null ? '–' : formatTime(s.a!)}'),
                  ),
                  OutlinedButton(
                    onPressed: () => cubit.setB(player.state.position),
                    child: Text('B ${s.b == null ? '–' : formatTime(s.b!)}'),
                  ),
                  if (s.a != null || s.b != null)
                    TextButton(
                      onPressed: cubit.clearLoop,
                      child: const Text('Clear'),
                    ),
                  if (s.a != null && s.b != null)
                    TextButton(
                      onPressed: () async {
                        final name = await _askName(context);
                        if (name != null) cubit.saveLoop(name);
                      },
                      child: const Text('Save loop'),
                    ),
                ],
              ),
              if (s.loops.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: [
                    for (final loop in s.loops)
                      InputChip(
                        label: Text(loop.name),
                        onPressed: () => cubit.applyLoop(loop),
                        onDeleted: () => cubit.deleteLoop(loop),
                      ),
                  ],
                ),
              Text('Speed  ${s.speed.toStringAsFixed(2)}x'),
              Slider(
                value: s.speed,
                min: PracticeCubit.minSpeed,
                max: PracticeCubit.maxSpeed,
                divisions: 20,
                semanticFormatterCallback: (v) =>
                    'Speed ${v.toStringAsFixed(2)} times',
                onChanged: cubit.setSpeed,
              ),
              Text('Key: ${s.semitones > 0 ? '+' : ''}${s.semitones}'),
              Slider(
                value: s.semitones.toDouble(),
                min: -PracticeCubit.maxKey.toDouble(),
                max: PracticeCubit.maxKey.toDouble(),
                divisions: PracticeCubit.maxKey * 2,
                onChanged: s.pitchSupported
                    ? (v) => cubit.setSemitones(v.round())
                    : null,
              ),
              if (!s.pitchSupported)
                Text(
                  'This phone cannot change the key.',
                  style: theme.textTheme.bodySmall,
                ),
              SquashSwitchTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Keep speed and key when I leave'),
                value: s.keep,
                onChanged: cubit.setKeep,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: cubit.exit,
                  child: const Text('Exit practice mode'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
