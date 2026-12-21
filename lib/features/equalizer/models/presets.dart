import 'dart:math';

const customPreset = 'Custom';

/// Where the points of every curve sit, in hertz.
const _points = [60.0, 230.0, 910.0, 3600.0, 14000.0];

/// Gains in decibels at [_points]. Devices have their own bands, so each curve
/// is read at whatever frequencies a device reports.
const presetCurves = <String, List<double>>{
  'Flat': [0, 0, 0, 0, 0],
  'Bass boost': [6, 4, 0, 0, 0],
  'Vocal': [-2, 0, 4, 3, 0],
  'Bollywood': [4, 2, 1, 3, 4],
  'Classical': [4, 2, -1, 2, 3],
  'Rock': [5, 3, -1, 3, 4],
  'Pop': [-1, 2, 4, 2, -1],
  'Acoustic': [3, 1, 1, 2, 2],
};

/// [curve] at [frequency], straight between points on a log scale.
double gainAt(List<double> curve, double frequency) {
  if (frequency <= _points.first) return curve.first;
  if (frequency >= _points.last) return curve.last;
  final next = _points.indexWhere((point) => point >= frequency);
  final low = log(_points[next - 1]);
  final part = (log(frequency) - low) / (log(_points[next]) - low);
  return curve[next - 1] + (curve[next] - curve[next - 1]) * part;
}

/// 60 Hz, 910 Hz, 3.6 kHz, 14 kHz.
String frequencyLabel(double hertz) {
  if (hertz < 1000) return '${hertz.round()} Hz';
  final kilo = (hertz / 1000).toStringAsFixed(1);
  return '${kilo.replaceFirst('.0', '')} kHz';
}
