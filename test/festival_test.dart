import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/festival/models/festival.dart';

import 'fake_music_repository.dart';

void main() {
  final all = Festival.parse(File('assets/festivals.json').readAsStringSync());
  DateTime d(int y, int m, int day, [int h = 12]) => DateTime(y, m, day, h);

  test('the bundled file parses, with the new year spanning two years', () {
    expect(all.length, greaterThan(15));
    expect(Festival.on(all, d(2026, 12, 31))?.id, 'newyear');
    expect(Festival.on(all, d(2027, 1, 1, 23))?.id, 'newyear');
    expect(Festival.on(all, d(2027, 1, 2)), isNull);
  });

  test('first and last days are included, others are not', () {
    expect(Festival.on(all, d(2026, 12, 20, 0))?.id, 'christmas');
    expect(Festival.on(all, d(2026, 12, 26, 23))?.id, 'christmas');
    expect(Festival.on(all, d(2026, 12, 27)), isNull);
    expect(Festival.on(all, d(2027, 1, 14))?.id, 'uttarayan');
  });

  test('a festival turned off in Settings is skipped', () {
    expect(Festival.on(all, d(2026, 12, 22), disabled: {'christmas'}), isNull);
  });

  test('bad files give none, and the mix matches keywords', () {
    expect(Festival.parse('not json'), isEmpty);
    expect(
      Festival.parse(
        jsonEncode({
          'festivals': [1, 'x'],
        }),
      ),
      isEmpty,
    );
    final navratri = all.firstWhere((f) => f.id == 'navratri');
    const garba = Song(
      id: '2',
      title: 'Garba Night',
      artist: 'A',
      duration: Duration(minutes: 3),
    );
    expect(navratri.mix([garba])?.songIds, [garba.id]);
    expect(navratri.mix([testSong]), isNull);
  });
}
