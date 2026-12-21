import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/rotating_artwork.dart';
import '../../../core/widgets/static_record.dart';
import '../cubit/wrapped_cubit.dart';
import '../models/wrapped_period.dart';

/// Cards are laid out at this size and scaled, so a shared picture is the same
/// on every phone: three times it is 1080 x 1920.
const wrappedCardSize = Size(360, 640);

typedef WrappedCard = ({Color background, Color text, Widget child});

const _cream = AppColors.lightBackground;
const _ink = AppColors.lightTextPrimary;

TextStyle _type(double size, [int weight = 700]) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: size,
  height: 1.15,
  fontVariations: [FontVariation('wght', weight.toDouble())],
);

/// The story, in order. The folder card is left out without folder names.
List<WrappedCard> wrappedCards(WrappedReady data, WrappedPeriod period) {
  final stats = data.stats;
  final song = stats.songs.first;
  final artist = stats.artists.firstOrNull;
  final folder = stats.folders.firstOrNull;
  final minutes = stats.time.inMinutes;

  Widget big(String text, [double size = 44]) =>
      Text(text, style: _type(size, 800), maxLines: 4);
  Widget line(String text) => Text(text, style: _type(20, 600), maxLines: 2);
  Widget cover(double size) => SizedBox.square(
    dimension: size,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CoverImage(artwork: data.artwork, title: song.name),
    ),
  );

  return [
    (
      background: AppColors.lightSecondary,
      text: _cream,
      child: _Stack([
        Center(child: _SpinningRecord(title: song.name)),
        big('Your ${period.title} on MelodySky'),
      ]),
    ),
    (
      background: AppColors.lightPrimary,
      text: _ink,
      child: _Stack([
        line('You listened for'),
        _CountUp(minutes),
        line(minutes == 1 ? 'minute' : 'minutes'),
      ]),
    ),
    (
      background: _ink,
      text: _cream,
      child: _Stack([
        line('Your top song'),
        Center(
          child: _SpinningRecord(
            title: song.name,
            artwork: data.artwork,
            diameter: 230,
          ),
        ),
        big(song.name, 34),
        line('${song.detail} · ${song.count} plays'),
      ]),
    ),
    (
      background: _cream,
      text: _ink,
      child: _Stack([big('Top songs', 34), _List(data, 5)]),
    ),
    (
      background: AppColors.darkSecondary,
      text: _ink,
      child: _Stack([
        line('Your top artist'),
        big(artist?.name ?? 'Unknown artist'),
        if (artist != null) line('${artist.count} plays'),
      ]),
    ),
    if (folder != null)
      (
        background: AppColors.darkPrimary,
        text: _ink,
        child: _Stack([
          line('You lived in'),
          big(folder.name, 52),
          // A year is all digits; a month has a name.
          line('this ${int.tryParse(period.title) == null ? 'month' : 'year'}'),
          line('${folder.count} plays from this folder'),
        ]),
      ),
    (
      background: AppColors.lightSecondary,
      text: _cream,
      child: _Stack([
        line('Your listening personality'),
        big(stats.personality, 52),
        line(switch (stats.personality) {
          'Night owl' => 'Most at home after 10 pm.',
          'Early riser' => 'Music before 9 in the morning.',
          'Weekend listener' => 'Saturdays and Sundays are yours.',
          _ => 'Music all through the day.',
        }),
      ]),
    ),
    (
      background: _ink,
      text: _cream,
      child: _Stack([
        big('My ${period.title}', 32),
        Row(
          spacing: 16,
          children: [
            cover(96),
            Expanded(child: line('$minutes minutes\n${stats.plays} plays')),
          ],
        ),
        _List(data, 3),
        if (artist != null) line('Top artist: ${artist.name}'),
        line(stats.personality),
      ]),
    ),
  ];
}

/// The card's background, its content and the wordmark.
class WrappedCardView extends StatelessWidget {
  const WrappedCardView({super.key, required this.card});

  final WrappedCard card;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: wrappedCardSize,
    child: ColoredBox(
      color: card.background,
      child: DefaultTextStyle(
        style: _type(16).copyWith(color: card.text),
        child: MediaQuery.withNoTextScaling(
          child: Padding(
            // Room for the progress bars above and the buttons below.
            padding: const EdgeInsets.fromLTRB(32, 56, 32, 24),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                Expanded(child: card.child),
                Text('MelodySky', style: _type(16, 800)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Items down the middle of a card, shrunk if they would not fit.
class _Stack extends StatelessWidget {
  const _Stack(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: wrappedCardSize.width - 64,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          spacing: 16,
          children: children,
        ),
      ),
    ),
  );
}

class _List extends StatelessWidget {
  const _List(this.data, this.count);

  final WrappedReady data;
  final int count;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .start,
    spacing: 8,
    children: [
      for (final (i, song) in data.stats.songs.take(count).indexed)
        Text(
          '${i + 1}  ${song.name}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _type(22, 600),
        ),
    ],
  );
}

class _CountUp extends StatelessWidget {
  const _CountUp(this.value);

  final int value;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 1200),
    curve: Curves.easeOut,
    builder: (context, shown, _) =>
        Text('${shown.round()}', style: _type(96, 800)),
  );
}

/// A record that drops in and keeps turning.
class _SpinningRecord extends StatefulWidget {
  const _SpinningRecord({
    required this.title,
    this.artwork,
    this.diameter = 250,
  });

  final String title;
  final Uint8List? artwork;
  final double diameter;

  @override
  State<_SpinningRecord> createState() => _SpinningRecordState();
}

class _SpinningRecordState extends State<_SpinningRecord>
    with SingleTickerProviderStateMixin {
  // The speed of the player's record.
  late final _turns = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context)) _turns.repeat();
  }

  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(
      begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0,
      end: 1,
    ),
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (context, t, record) => Transform.translate(
      offset: Offset(0, -80 * (1 - t)),
      child: Opacity(opacity: t, child: record),
    ),
    child: StaticRecord(
      diameter: widget.diameter,
      title: widget.title,
      artwork: widget.artwork,
      turns: _turns,
    ),
  );
}
