import 'package:equatable/equatable.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

/// A month or a year that has a Wrapped story.
class WrappedPeriod extends Equatable {
  const WrappedPeriod._(this.id, this.title, this.from, this.to);

  /// The month before [now], ready from the 1st.
  factory WrappedPeriod.lastMonth(DateTime now) {
    final from = DateTime(now.year, now.month - 1);
    return WrappedPeriod._(
      '${from.year}-${from.month}',
      _months[from.month - 1],
      from,
      DateTime(now.year, now.month),
    );
  }

  /// This year from 1 December, the year before until then.
  factory WrappedPeriod.lastYear(DateTime now) {
    final year = now.month == DateTime.december ? now.year : now.year - 1;
    return WrappedPeriod._(
      '$year',
      '$year',
      DateTime(year),
      DateTime(year + 1),
    );
  }

  /// Fewer plays than this make too thin a story.
  static const minPlays = 20;

  final String id;
  final String title;
  final DateTime from;
  final DateTime to;

  @override
  List<Object?> get props => [id];
}
