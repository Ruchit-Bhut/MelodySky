import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../library/cubit/library_cubit.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../cubit/wifi_transfer_cubit.dart';
import '../cubit/wifi_transfer_state.dart';
import '../data/transfer_platform.dart';
import '../data/transfer_server.dart';

class WifiTransferPage extends StatelessWidget {
  const WifiTransferPage({super.key});

  /// [navCubit] belongs to the shell; "Open folder" goes through it.
  static Route<void> route(NavCubit navCubit) => MaterialPageRoute<void>(
    builder: (_) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: navCubit),
        BlocProvider(
          create: (context) {
            final library = context.read<LibraryCubit>();
            return WifiTransferCubit(
              const TransferPlatform(),
              // A scan that is already running would miss the newest file.
              onSaved: () => library.load().whenComplete(library.load),
            )..startIfSupported();
          },
        ),
      ],
      child: const WifiTransferPage(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<WifiTransferCubit>();
    return GlowPage(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Wi-Fi transfer')),
        body: SafeArea(
          child: !cubit.supported
              ? const _Message('Wi-Fi transfer works on Android phones only.')
              : BlocBuilder<WifiTransferCubit, WifiTransferState>(
                  builder: (context, state) => switch (state) {
                    WifiTransferStarting() => const Center(
                      child: CircularProgressIndicator(),
                    ),
                    final WifiTransferRunning running => _Running(running),
                    WifiTransferNoWifi() => _Message(
                      'Connect your phone to Wi-Fi, the same network as your '
                      'computer, then try again.',
                      action: 'Try again',
                      onPressed: cubit.start,
                    ),
                    WifiTransferError(:final message) => _Message(
                      message,
                      action: 'Try again',
                      onPressed: cubit.start,
                    ),
                    WifiTransferIdle(:final added, :final timedOut) => _Message(
                      [
                        if (timedOut) 'Stopped after 10 minutes without use.',
                        if (added > 0)
                          'Done – ${counted(added, 'song')} added.'
                        else
                          'Transfer is off.',
                      ].join('\n'),
                      action: 'Start',
                      onPressed: cubit.start,
                    ),
                  },
                ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action, this.onPressed});

  final String text;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (action != null)
            FilledButton.tonal(onPressed: onPressed, child: Text(action!)),
        ],
      ),
    ),
  );
}

class _Running extends StatelessWidget {
  const _Running(this.state);

  final WifiTransferRunning state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final quiet = TextStyle(color: colors.onSurfaceVariant);
    final folder = state.transfers
        .lastWhere(
          (t) => t.folderPath != null,
          orElse: () => const Transfer(id: -1, name: '', size: 0),
        )
        .folderPath;
    const big = TextStyle(
      fontFamily: 'Manrope',
      fontSize: 24,
      fontVariations: [FontVariation('wght', 700)],
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'On your computer, on the same Wi-Fi, open',
          textAlign: TextAlign.center,
          style: quiet,
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: SelectableText(state.address, style: big),
        ),
        const SizedBox(height: 16),
        Center(
          child: Container(
            // A light frame in both themes, so cameras can read the code.
            color: AppColors.lightSurface,
            padding: const EdgeInsets.all(8),
            child: QrImageView(
              data: state.address,
              size: 180,
              semanticsLabel: 'QR code for ${state.address}',
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('PIN', textAlign: TextAlign.center, style: quiet),
        Semantics(
          label: 'PIN ${state.pin.split('').join(' ')}',
          excludeSemantics: true,
          child: Text(
            state.pin,
            textAlign: TextAlign.center,
            style: big.copyWith(fontSize: 40, letterSpacing: 8),
          ),
        ),
        Text(
          'Keep this page open while songs are sent.',
          textAlign: TextAlign.center,
          style: quiet,
        ),
        const SizedBox(height: 16),
        if (state.finished) ...[
          Text(
            'Done – ${counted(state.added, 'song')} added',
            textAlign: TextAlign.center,
            style: big,
          ),
          if (folder != null)
            Center(
              child: FilledButton(
                onPressed: () {
                  final nav = context.read<NavCubit>();
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  nav.openFolder(folder);
                },
                child: const Text('Open folder'),
              ),
            ),
          const SizedBox(height: 8),
        ],
        // Newest on top, where it is seen without scrolling.
        for (final transfer in state.transfers.reversed)
          ListTile(
            key: ValueKey(transfer.id),
            title: Text(
              transfer.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Column(
              crossAxisAlignment: .start,
              spacing: 4,
              children: [
                LinearProgressIndicator(value: transfer.progress),
                Text(
                  '${(transfer.size / (1024 * 1024)).toStringAsFixed(1)} MB · '
                  '${switch (transfer.status) {
                    TransferStatus.receiving => '${(transfer.progress * 100).floor()}%',
                    TransferStatus.saving => 'Saving…',
                    TransferStatus.done => 'Added',
                    TransferStatus.failed => 'Failed',
                  }}',
                  style: TextStyle(
                    color: transfer.status == TransferStatus.failed
                        ? colors.error
                        : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
