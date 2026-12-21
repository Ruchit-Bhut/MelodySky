import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/repositories/device_library.dart';

void main() {
  testWidgets('reads songs from the platform, filling missing names', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      DeviceLibrary.channel,
      (call) async => [
        {'id': '7', 'durationMs': 61000, 'uri': 'content://media/7'},
      ],
    );

    final (:song, :uri) = (await const DeviceLibrary().songs()).single;

    expect(song.id, '7');
    expect(song.title, 'Unknown title');
    expect(song.artist, 'Unknown artist');
    expect(song.duration, const Duration(seconds: 61));
    expect(uri.toString(), 'content://media/7');
  });
}
