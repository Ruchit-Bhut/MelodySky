import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/utils/display_name.dart';

void main() {
  test('file-like titles become readable', () {
    const cases = {
      // The request's examples.
      'Eenie_Meenie__28Album_Version_29': 'Eenie Meenie (Album Version)',
      'Love%20Me': 'Love Me',
      // More.
      '01 - Tum Hi Ho': 'Tum Hi Ho',
      '07. Kesariya.mp3': 'Kesariya',
      'Raabta (PagalWorld.com)': 'Raabta',
      'Senorita [www.songspk.info]': 'Senorita',
      'Believer (Official Video) HD': 'Believer',
      'Perfect - 320Kbps': 'Perfect',
      'Shape_of__You Official Audio': 'Shape of You',
      'Apna Bana Le - Lyrics': 'Apna Bana Le',
      'Baby %28Remix%29': 'Baby (Remix)',
      'Kabira - DJMaza.com': 'Kabira',
      // Left alone.
      '7 Years': '7 Years',
      'Summer of 69': 'Summer of 69',
      'Lyrics to Go': 'Lyrics to Go',
      'Track_28': 'Track 28',
      'Love Story (Taylor\'s Version)': 'Love Story (Taylor\'s Version)',
    };
    cases.forEach(
      (raw, shown) => expect(DisplayNameFormatter.clean(raw), shown),
    );
  });

  test('a missing artist comes from the title, else the folder', () {
    expect(
      DisplayNameFormatter.format(
        title: 'Justin Bieber - Intentions (Official Video)',
        artist: 'Unknown artist',
      ),
      (title: 'Intentions', artist: 'Justin Bieber'),
    );
    expect(
      DisplayNameFormatter.format(
        title: 'Intentions',
        folder: '/storage/emulated/0/Music/Justin Bieber',
      ),
      (title: 'Intentions', artist: 'Justin Bieber'),
    );
    // A tagged artist is kept, and the title is not split.
    expect(
      DisplayNameFormatter.format(title: 'Yellow - Live', artist: 'Coldplay'),
      (title: 'Yellow - Live', artist: 'Coldplay'),
    );
    expect(DisplayNameFormatter.format(title: 'Song'), (
      title: 'Song',
      artist: 'Unknown artist',
    ));
  });
}
