/// Where the day is, for the colour of the lights behind the screens.
enum TimePhase {
  dawn('Dawn'),
  day('Day'),
  dusk('Dusk'),
  night('Night');

  const TimePhase(this.label);

  final String label;

  // shortcut: fixed times, not the real sunrise and sunset; add a calculation
  // from an approximate location if the difference matters.
  /// Minutes after midnight at which each phase starts. Night runs across
  /// midnight, to the next dawn.
  static const _starts = {
    TimePhase.dawn: 5 * 60 + 30,
    TimePhase.day: 8 * 60,
    TimePhase.dusk: 17 * 60,
    TimePhase.night: 19 * 60 + 30,
  };

  static TimePhase at(DateTime time) {
    final minute = time.hour * 60 + time.minute;
    TimePhase phase = TimePhase.night;
    for (final entry in _starts.entries) {
      if (minute >= entry.value) phase = entry.key;
    }
    // Before dawn it is still last night.
    return minute < _starts[TimePhase.dawn]! ? TimePhase.night : phase;
  }

  /// When the phase after the one at [time] begins.
  static DateTime nextChange(DateTime time) {
    final minute = time.hour * 60 + time.minute;
    final today = DateTime(time.year, time.month, time.day);
    for (final start in _starts.values) {
      if (start > minute) return today.add(Duration(minutes: start));
    }
    // Past the last start of the day: the next one is tomorrow's dawn.
    return DateTime(
      time.year,
      time.month,
      time.day + 1,
      0,
      _starts[TimePhase.dawn]!,
    );
  }
}
