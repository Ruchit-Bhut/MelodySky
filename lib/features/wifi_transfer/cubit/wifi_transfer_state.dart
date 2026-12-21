import 'package:equatable/equatable.dart';

import '../data/transfer_server.dart';

sealed class WifiTransferState extends Equatable {
  const WifiTransferState();

  @override
  List<Object?> get props => const [];
}

/// The server is off.
final class WifiTransferIdle extends WifiTransferState {
  const WifiTransferIdle({this.added = 0, this.timedOut = false});

  /// Songs received before it stopped.
  final int added;
  final bool timedOut;

  @override
  List<Object?> get props => [added, timedOut];
}

final class WifiTransferNoWifi extends WifiTransferState {
  const WifiTransferNoWifi();
}

final class WifiTransferStarting extends WifiTransferState {
  const WifiTransferStarting();
}

final class WifiTransferRunning extends WifiTransferState {
  const WifiTransferRunning({
    required this.ip,
    required this.port,
    required this.pin,
    this.transfers = const [],
  });

  final String ip;
  final int port;
  final String pin;

  /// Oldest first.
  final List<Transfer> transfers;

  String get address => 'http://$ip:$port';

  int get added =>
      transfers.where((t) => t.status == TransferStatus.done).length;

  /// Something arrived and nothing is still on its way.
  bool get finished =>
      transfers.isNotEmpty &&
      transfers.every(
        (t) =>
            t.status == TransferStatus.done ||
            t.status == TransferStatus.failed,
      );

  WifiTransferRunning copyWith({List<Transfer>? transfers}) =>
      WifiTransferRunning(
        ip: ip,
        port: port,
        pin: pin,
        transfers: transfers ?? this.transfers,
      );

  @override
  List<Object?> get props => [ip, port, pin, transfers];
}

final class WifiTransferError extends WifiTransferState {
  const WifiTransferError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
