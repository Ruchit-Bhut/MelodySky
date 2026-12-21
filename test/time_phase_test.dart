import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/theme/time_phase.dart';

DateTime t(int h, int m, [int day = 10]) => DateTime(2026, 12, day, h, m);

void main() {
  test('phases at the edges, and across midnight', () {
    expect(TimePhase.at(t(5, 29)), TimePhase.night);
    expect(TimePhase.at(t(5, 30)), TimePhase.dawn);
    expect(TimePhase.at(t(7, 59)), TimePhase.dawn);
    expect(TimePhase.at(t(8, 0)), TimePhase.day);
    expect(TimePhase.at(t(16, 59)), TimePhase.day);
    expect(TimePhase.at(t(17, 0)), TimePhase.dusk);
    expect(TimePhase.at(t(19, 29)), TimePhase.dusk);
    expect(TimePhase.at(t(19, 30)), TimePhase.night);
    expect(TimePhase.at(t(23, 59)), TimePhase.night);
    expect(TimePhase.at(t(0, 0)), TimePhase.night);
    expect(TimePhase.at(t(3, 15)), TimePhase.night);
  });

  test('the next change is the next boundary, tomorrow after 19:30', () {
    expect(TimePhase.nextChange(t(6, 0)), t(8, 0));
    expect(TimePhase.nextChange(t(17, 0)), t(19, 30));
    expect(TimePhase.nextChange(t(20, 0)), t(5, 30, 11));
    expect(TimePhase.nextChange(t(1, 0)), t(5, 30));
  });
}
