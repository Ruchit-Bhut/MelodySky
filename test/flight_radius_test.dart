import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/features/player/widgets/player_launch.dart';

void main() {
  test('the cover is square-cornered at the start and a circle on arrival', () {
    double radius(double side) =>
        flightRadius(corner: 8, side: side, from: 48, to: 108);
    expect(radius(48), 8);
    expect(radius(108), 54);
    // Half way in size is half way to round, whatever the timing curve.
    expect(radius(78), closeTo((8 + 39) / 2, 0.001));
  });
}
