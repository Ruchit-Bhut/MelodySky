import 'package:equatable/equatable.dart';

import '../../../core/models/song.dart';
import '../models/home_summary.dart';
import '../models/mixes.dart';

/// The mixes made on one day, so they hold still until the next.
class MixCache extends Equatable {
  const MixCache(this.day, this.mixes);

  final String day;
  final List<Mix> mixes;

  @override
  List<Object?> get props => [day, mixes];
}

/// A mix with the songs of it that are still in the library.
typedef HomeMix = ({Mix mix, List<Song> songs});

sealed class HomeState extends Equatable {
  const HomeState(this.cache);

  final MixCache? cache;

  @override
  List<Object?> get props => [cache];
}

/// No library to build from yet.
final class HomeLoading extends HomeState {
  const HomeLoading([super.cache]);
}

final class HomeLoaded extends HomeState {
  const HomeLoaded(this.summary, this.mixes, MixCache super.cache);

  final HomeSummary summary;
  final List<HomeMix> mixes;

  @override
  List<Object?> get props => [cache, summary, mixes];
}
