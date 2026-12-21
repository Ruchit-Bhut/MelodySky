import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../cubit/cast_cubit.dart';

IconData _iconFor(String? model) {
  final m = (model ?? '').toLowerCase();
  return m.contains('home') || m.contains('nest') || m.contains('audio')
      ? PhosphorIconsRegular.speakerHigh
      : PhosphorIconsRegular.television;
}

/// The cast icon: it lights up while casting and opens the device picker.
class CastButton extends StatelessWidget {
  const CastButton({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocSelector<CastCubit, CastState, bool>(
        selector: (s) => s.casting,
        builder: (context, casting) => IconButton(
          tooltip: 'Cast',
          icon: Icon(
            casting
                ? PhosphorIconsFill.screencast
                : PhosphorIconsRegular.screencast,
            color: casting ? Theme.of(context).colorScheme.primary : null,
          ),
          onPressed: () => showCastSheet(context),
        ),
      );
}

Future<void> showCastSheet(BuildContext context) async {
  final cubit = context.read<CastCubit>();
  unawaited(cubit.discover());
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(value: cubit, child: const _Sheet()),
  );
  await cubit.stopDiscovery();
}

class _Sheet extends StatelessWidget {
  const _Sheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: BlocConsumer<CastCubit, CastState>(
      listenWhen: (a, b) => a.casting != b.casting && b.casting,
      listener: (context, _) => Navigator.of(context).pop(),
      builder: (context, state) {
        final cubit = context.read<CastCubit>();
        return ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Play on',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (state.message != null)
              ListTile(
                leading: Icon(
                  PhosphorIconsRegular.warningCircle,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(state.message!),
              ),
            if (state.status == CastStatus.connecting)
              ListTile(
                leading: const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                title: Text('Connecting to ${state.device?.name}…'),
              )
            else if (state.casting)
              ListTile(
                leading: const Icon(PhosphorIconsFill.screencast),
                title: Text('Playing on ${state.device?.name}'),
                trailing: TextButton(
                  onPressed: cubit.stop,
                  child: const Text('Stop casting'),
                ),
              )
            else if (state.targets.isEmpty)
              const ListTile(
                leading: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                title: Text('Looking for TVs and speakers on this Wi-Fi…'),
              )
            else
              for (final t in state.targets)
                ListTile(
                  leading: Icon(_iconFor(t.model)),
                  title: Text(t.name),
                  subtitle: t.model == null ? null : Text(t.model!),
                  onTap: () => cubit.cast(t),
                ),
          ],
        );
      },
    ),
  );
}
