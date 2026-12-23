import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../cubit/listen_together_cubit.dart';

class ListenTogetherPage extends StatelessWidget {
  const ListenTogetherPage({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const ListenTogetherPage());

  @override
  Widget build(BuildContext context) => GlowPage(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Listen together')),
      body: SafeArea(
        child: BlocBuilder<ListenTogetherCubit, ListenState>(
          buildWhen: (a, b) =>
              a.mode != b.mode ||
              a.guests != b.guests ||
              a.title != b.title ||
              a.error != b.error,
          builder: (context, state) => switch (state.mode) {
            ListenMode.idle => _Start(error: state.error),
            ListenMode.joining => const Center(
              child: CircularProgressIndicator(),
            ),
            ListenMode.hosting => _Host(state: state),
            ListenMode.guest => _Guest(state: state),
          },
        ),
      ),
    ),
  );
}

class _Start extends StatefulWidget {
  const _Start({this.error});

  final String? error;

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  final _name = TextEditingController(text: 'My phone');
  final _code = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final cubit = context.read<ListenTogetherCubit>();
    final text = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const _ScanPage()));
    if (text != null) await cubit.joinFromQr(text, _name.text);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ListenTogetherCubit>();
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Phones on the same Wi-Fi hear the same song together. '
          'Guests do not need the song.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          maxLength: 30,
          decoration: const InputDecoration(labelText: 'Your name'),
        ),
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              widget.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => cubit.startHosting(_name.text.trim()),
          icon: const Icon(PhosphorIconsRegular.broadcast),
          label: const Text('Start a session'),
        ),
        const SizedBox(height: 32),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 4,
          decoration: const InputDecoration(labelText: '4-digit code'),
        ),
        OutlinedButton(
          onPressed: () => cubit.joinWithCode(_code.text, _name.text),
          child: const Text('Join with code'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _scan,
          icon: const Icon(PhosphorIconsRegular.scan),
          label: const Text('Scan QR code'),
        ),
      ],
    );
  }
}

class _ScanPage extends StatelessWidget {
  const _ScanPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan the host\'s code')),
    body: MobileScanner(
      onDetect: (capture) {
        final text = capture.barcodes.firstOrNull?.rawValue;
        if (text != null) Navigator.of(context).pop(text);
      },
    ),
  );
}

class _Host extends StatelessWidget {
  const _Host({required this.state});

  final ListenState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ListenTogetherCubit>();
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Text(
            state.code,
            style: text.displayMedium?.copyWith(letterSpacing: 8),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          // White behind the code, so any phone can read it in dark mode.
          child: ColoredBox(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: QrImageView(
                data: context.read<ListenTogetherCubit>().state.qr,
                size: 180,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Play music as usual: everyone who joined hears it.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Text('Listening (${state.guests.length})', style: text.titleMedium),
        if (state.guests.isEmpty) const Text('Nobody has joined yet.'),
        for (final guest in state.guests)
          ListTile(
            leading: const Icon(PhosphorIconsRegular.user),
            title: Text(guest.name),
            trailing: IconButton(
              tooltip: 'Remove ${guest.name}',
              icon: const Icon(PhosphorIconsRegular.userMinus),
              onPressed: () => cubit.remove(guest.id),
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: cubit.end, child: const Text('End session')),
      ],
    );
  }
}

class _Guest extends StatelessWidget {
  const _Guest({required this.state});

  final ListenState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: colors.secondary,
          child: ListTile(
            textColor: colors.onSecondary,
            leading: Icon(
              PhosphorIconsRegular.headphones,
              color: colors.onSecondary,
            ),
            title: Text('Listening with ${state.hostName}\'s phone'),
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(PhosphorIconsRegular.vinylRecord, size: 120),
                  const SizedBox(height: 16),
                  Text(
                    state.title.isEmpty ? 'Waiting for the host…' : state.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  Text(state.artist),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: OutlinedButton(
            onPressed: context.read<ListenTogetherCubit>().leave,
            child: const Text('Leave'),
          ),
        ),
      ],
    );
  }
}
