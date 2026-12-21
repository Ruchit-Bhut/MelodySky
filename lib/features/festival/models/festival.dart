import 'dart:convert';

import 'package:equatable/equatable.dart';

import '../../../core/models/song.dart';
import '../../home/models/mixes.dart';

/// One run of days, from `assets/festivals.json`.
class Festival extends Equatable {
  const Festival({
    required this.id,
    required this.name,
    required this.start,
    required this.end,
    required this.banner,
    this.keywords = const [],
    this.wrapped = false,
  });

  /// Null for an entry that is not one.
  static Festival? fromJson(Object? json) {
    if (json case {
      'id': final String id,
      'name': final String name,
      'start': final String start,
      'end': final String end,
      'banner': final String banner,
    }) {
      final from = DateTime.tryParse(start);
      final to = DateTime.tryParse(end);
      if (from == null || to == null) return null;
      return Festival(
        id: id,
        name: name,
        start: DateTime(from.year, from.month, from.day),
        end: DateTime(to.year, to.month, to.day),
        banner: banner,
        keywords: [
          if (json['keywords'] case final List<dynamic> list)
            ...list.whereType<String>(),
        ],
        wrapped: json['wrapped'] == true,
      );
    }
    return null;
  }

  /// A file that cannot be read gives no festivals, never a crash.
  static List<Festival> parse(String source) {
    try {
      if (jsonDecode(source) case {'festivals': final List<dynamic> list}) {
        return [for (final item in list) ?Festival.fromJson(item)];
      }
    } on FormatException {
      // Falls through to none.
    }
    return const [];
  }

  /// The festival on [day] that is not in [disabled], or null.
  static Festival? on(
    List<Festival> all,
    DateTime day, {
    Set<String> disabled = const {},
  }) {
    final date = DateTime(day.year, day.month, day.day);
    return all
        .where(
          (f) =>
              !disabled.contains(f.id) &&
              !date.isBefore(f.start) &&
              !date.isAfter(f.end),
        )
        .firstOrNull;
  }

  final String id;
  final String name;

  /// Dates only, the last day included.
  final DateTime start;
  final DateTime end;
  final String banner;

  /// Words in a song's title, artist, album or folder that mark it as fitting.
  final List<String> keywords;

  /// Offers the year's Wrapped story.
  final bool wrapped;

  /// The small mark next to the greeting.
  String get mark => switch (id) {
    'navratri' || 'diwali' => '🪔',
    'uttarayan' => '🪁',
    'holi' => '🎨',
    'christmas' => '🎄',
    _ => '🎆',
  };

  /// A mix of the songs that fit, or null when none does.
  Mix? mix(List<Song> songs) {
    if (keywords.isEmpty) return null;
    final ids = [
      for (final song in songs)
        if (keywords.any(
          '${song.title} ${song.artist} ${song.album} ${song.folder}'
              .toLowerCase()
              .contains,
        ))
          song.id,
    ];
    return ids.isEmpty
        ? null
        : Mix(
            id: 'festival:$id',
            name: '$name mix',
            description: 'For the festival',
            songIds: ids,
          );
  }

  @override
  List<Object?> get props => [id, start, end];
}
