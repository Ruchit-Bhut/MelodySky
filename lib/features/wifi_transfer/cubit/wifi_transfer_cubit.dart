import 'dart:async';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/transfer_platform.dart';
import '../data/transfer_server.dart';
import 'wifi_transfer_state.dart';

/// Runs the transfer server while its page is open.
class WifiTransferCubit extends Cubit<WifiTransferState> {
  WifiTransferCubit(
    this._platform, {
    required this.onSaved,
    this.port = 8080,
    this.idleLimit = const Duration(minutes: 10),
  }) : super(const WifiTransferIdle());

  final Duration idleLimit;
  final TransferPlatform _platform;

  /// Puts a new song into the app's library.
  final void Function() onSaved;
  final int port;

  TransferServer? _server;
  Timer? _idle;

  bool get supported => _platform.supported;

  Future<void> startIfSupported() async {
    if (supported) await start();
  }

  Future<void> start() async {
    if (state is WifiTransferStarting || state is WifiTransferRunning) return;
    emit(const WifiTransferStarting());
    try {
      final ip = await _platform.wifiAddress();
      if (isClosed) return;
      if (ip == null) return emit(const WifiTransferNoWifi());
      if (!await _platform.requestAccess()) {
        if (!isClosed) {
          emit(
            const WifiTransferError(
              'Allow music access in Settings to receive songs.',
            ),
          );
        }
        return;
      }
      final pin = '${Random.secure().nextInt(10000)}'.padLeft(4, '0');
      final server = TransferServer(
        pin: pin,
        save: _platform.save,
        tempDirectory: await _platform.tempDirectory(),
        onTransfer: _onTransfer,
        onActivity: _restartIdle,
      );
      await server.start(port: port);
      // The page may have been left while starting.
      if (isClosed) return await server.close();
      _server = server;
      await _platform.keepAwake(true);
      if (isClosed) return;
      _restartIdle();
      emit(WifiTransferRunning(ip: ip, port: server.port, pin: pin));
    } catch (error, stackTrace) {
      await _shutDown();
      if (isClosed) return;
      addError(error, stackTrace);
      emit(const WifiTransferError('Could not start the transfer.'));
    }
  }

  void _restartIdle() {
    _idle?.cancel();
    _idle = Timer(idleLimit, () => stop(timedOut: true));
  }

  void _onTransfer(Transfer transfer) {
    final current = state;
    if (isClosed || current is! WifiTransferRunning) return;
    final known = current.transfers.any((t) => t.id == transfer.id);
    emit(
      current.copyWith(
        transfers: [
          for (final t in current.transfers) t.id == transfer.id ? transfer : t,
          if (!known) transfer,
        ],
      ),
    );
    if (transfer.status == TransferStatus.done) onSaved();
  }

  Future<void> stop({bool timedOut = false}) async {
    final current = state;
    if (current is! WifiTransferRunning) return;
    emit(WifiTransferIdle(added: current.added, timedOut: timedOut));
    await _shutDown();
  }

  Future<void> _shutDown() async {
    _idle?.cancel();
    final server = _server;
    _server = null;
    if (server == null) return;
    await server.close();
    await _platform.keepAwake(false);
  }

  @override
  Future<void> close() async {
    await _shutDown();
    return super.close();
  }
}
