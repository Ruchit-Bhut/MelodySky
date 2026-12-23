import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/theme/motion.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/tab_app_bar.dart';
import '../../library/cubit/library_cubit.dart';
import '../../library/cubit/library_state.dart';
import '../../shell/widgets/tab_scroll_controller.dart';
import '../../equalizer/view/equalizer_page.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../../wifi_transfer/view/wifi_transfer_page.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';
import '../widgets/settings_dropdown_tile.dart';
import '../widgets/theme_mode_picker.dart';
import '../widgets/settings_section.dart';
import '../../festival/widgets/festival_settings.dart';
import '../../gestures/widgets/gesture_settings.dart';
import '../../listen_together/view/listen_together_page.dart';
import '../widgets/phase_preview.dart';
import '../widgets/settings_tile.dart';
import 'hidden_folders_page.dart';
import '../../../core/widgets/squash_switch.dart';

// Placeholder until the policy is published.
const _privacyPolicyUrl = 'https://example.com/melodysky/privacy';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: TabScrollController(
        index: index,
        builder: (context, controller) => CustomScrollView(
          controller: controller,
          slivers: const [
            TabAppBar(
              title: 'Settings',
              subtitle: 'Theme, library and playback',
              icon: PhosphorIconsRegular.gear,
            ),
            SliverPadding(
              padding: EdgeInsets.only(bottom: kFloatingNavBarSpace),
              // Not lazy: the list is short and every section keeps its state.
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: .stretch,
                  children: [
                    _AppearanceSection(),
                    _LibrarySection(),
                    _PlaybackSection(),
                    GestureSettings(),
                    _LyricsSection(),
                    _AboutSection(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsCubit>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SettingsSection(
      header: 'Appearance',
      children: [
        Column(
          children: [
            BlocSelector<SettingsCubit, SettingsState, AppThemeMode>(
              selector: (state) => state.themeMode,
              builder: (context, mode) => ThemeModePicker(
                mode: mode,
                onSelected: settings.setThemeMode,
              ),
            ),
            SettingsSection.divider(context),
            BlocSelector<SettingsCubit, SettingsState, bool>(
              selector: (state) => state.scratchToSeek,
              builder: (context, scratch) => SettingsTile(
                icon: PhosphorIconsRegular.vinylRecord,
                title: 'Scratch to seek',
                subtitle: 'Turn the record to move through the song',
                onTap: () => settings.setScratchToSeek(!scratch),
                trailing: SquashSwitch(
                  value: scratch,
                  onChanged: settings.setScratchToSeek,
                ),
              ),
            ),
            SettingsSection.divider(context),
            BlocSelector<SettingsCubit, SettingsState, bool>(
              selector: (state) => state.backgroundGlow,
              builder: (context, glow) => SettingsTile(
                icon: PhosphorIconsRegular.sunHorizon,
                title: 'Background glow',
                subtitle: 'Soft coloured light behind each screen',
                onTap: () => settings.setBackgroundGlow(!glow),
                trailing: SquashSwitch(
                  value: glow,
                  onChanged: settings.setBackgroundGlow,
                ),
              ),
            ),
            SettingsSection.divider(context),
            BlocSelector<SettingsCubit, SettingsState, bool>(
              selector: (state) => state.followTimeOfDay,
              builder: (context, follow) => SettingsTile(
                icon: PhosphorIconsRegular.clock,
                title: 'Background follows time of day',
                subtitle:
                    'Dawn, Day, Dusk and Night lights; off is always Dusk',
                onTap: () => settings.setFollowTimeOfDay(!follow),
                trailing: SquashSwitch(
                  value: follow,
                  onChanged: settings.setFollowTimeOfDay,
                ),
              ),
            ),
            const PhasePreview(),
            SettingsSection.divider(context),
            const FestivalSettings(),
            SettingsSection.divider(context),
            BlocSelector<SettingsCubit, SettingsState, bool>(
              selector: (state) => state.startupAnimation,
              builder: (context, intro) => SettingsTile(
                icon: PhosphorIconsRegular.vinylRecord,
                title: 'Startup animation',
                subtitle: 'Play the record intro when the app opens',
                onTap: () => settings.setStartupAnimation(!intro),
                trailing: SquashSwitch(
                  value: intro,
                  onChanged: settings.setStartupAnimation,
                ),
              ),
            ),
            SettingsSection.divider(context),
            BlocSelector<SettingsCubit, SettingsState, bool>(
              selector: (state) => state.reduceEffects,
              builder: (context, reduce) => SettingsTile(
                icon: PhosphorIconsRegular.drop,
                title: 'Reduce effects',
                subtitle: 'Solid navigation bar, no blur',
                onTap: () => settings.setReduceEffects(!reduce),
                trailing: SquashSwitch(
                  value: reduce,
                  onChanged: settings.setReduceEffects,
                ),
              ),
            ),
            AnimatedSize(
              duration: Motion.of(context).normal,
              curve: Motion.standard,
              alignment: Alignment.topCenter,
              child: isDark
                  ? Column(
                      children: [
                        SettingsSection.divider(context),
                        BlocSelector<SettingsCubit, SettingsState, bool>(
                          selector: (state) => state.amoledBlack,
                          builder: (context, amoled) => SettingsTile(
                            icon: PhosphorIconsRegular.moon,
                            title: 'Pure black (AMOLED)',
                            onTap: settings.toggleAmoled,
                            trailing: SquashSwitch(
                              value: amoled,
                              onChanged: (_) => settings.toggleAmoled(),
                            ),
                          ),
                        ),
                      ],
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ],
    );
  }
}

class _LibrarySection extends StatelessWidget {
  const _LibrarySection();

  Future<void> _rescan(BuildContext context) async {
    final library = context.read<LibraryCubit>();
    final messenger = ScaffoldMessenger.of(context);
    await library.load();
    final state = library.state;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          state.status == LibraryStatus.failed
              ? state.errorMessage!
              : 'Library updated · ${state.songs.length} songs',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsCubit>();
    return SettingsSection(
      header: 'Library',
      children: [
        BlocSelector<LibraryCubit, LibraryState, bool>(
          selector: (state) => state.status == LibraryStatus.loading,
          builder: (context, scanning) => SettingsTile(
            icon: PhosphorIconsRegular.arrowsClockwise,
            title: 'Rescan music',
            onTap: scanning ? null : () => _rescan(context),
            trailing: scanning ? const Text('Scanning…') : null,
          ),
        ),
        BlocSelector<SettingsCubit, SettingsState, Duration>(
          selector: (state) => state.minSongDuration,
          builder: (context, minimum) => SettingsDropdownTile<Duration>(
            icon: PhosphorIconsRegular.timer,
            title: 'Ignore short audio',
            value: minimum,
            onSelected: settings.setMinSongDuration,
            options: [
              (value: Duration.zero, label: 'Off', icon: null),
              for (final s in [15, 30, 60])
                (value: Duration(seconds: s), label: '$s s', icon: null),
            ],
          ),
        ),
        SettingsTile(
          icon: PhosphorIconsRegular.wifiHigh,
          title: 'Wi-Fi transfer',
          subtitle: 'Send songs from your computer',
          trailing: const Icon(PhosphorIconsRegular.caretRight),
          onTap: () =>
              Navigator.of(context)
                  .push(WifiTransferPage.route(context.read<NavCubit>())),
        ),
        SettingsTile(
          icon: PhosphorIconsRegular.broadcast,
          title: 'Listen together',
          subtitle: 'Play a song in sync on phones on this Wi-Fi',
          trailing: const Icon(PhosphorIconsRegular.caretRight),
          onTap: () => Navigator.of(context).push(ListenTogetherPage.route()),
        ),
        SettingsTile(
          icon: PhosphorIconsRegular.folderDashed,
          title: 'Hidden folders',
          trailing: const Icon(PhosphorIconsRegular.caretRight),
          onTap: () => Navigator.of(context).push(
            sharedAxisRoute<void>(context, (_) => const HiddenFoldersPage()),
          ),
        ),
        BlocSelector<SettingsCubit, SettingsState, int>(
          selector: (state) => state.hiddenSongs.length,
          builder: (context, hidden) => hidden == 0
              ? const SizedBox.shrink()
              : SettingsTile(
                  icon: PhosphorIconsRegular.eyeSlash,
                  title: 'Hidden songs',
                  subtitle: '$hidden hidden. Tap to show them all.',
                  onTap: context.read<SettingsCubit>().showHiddenSongs,
                ),
        ),
      ],
    );
  }
}

class _PlaybackSection extends StatelessWidget {
  const _PlaybackSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsCubit>();
    return SettingsSection(
      header: 'Playback',
      children: [
        BlocSelector<SettingsCubit, SettingsState, bool>(
          selector: (state) => state.gaplessPlayback,
          builder: (context, gapless) => SettingsTile(
            icon: PhosphorIconsRegular.infinity,
            title: 'Gapless playback',
            onTap: () => settings.setGapless(!gapless),
            trailing: SquashSwitch(
              value: gapless,
              onChanged: settings.setGapless,
            ),
          ),
        ),
        BlocSelector<SettingsCubit, SettingsState, Duration>(
          selector: (state) => state.defaultSleepTimer ?? Duration.zero,
          builder: (context, timer) => SettingsDropdownTile<Duration>(
            icon: PhosphorIconsRegular.moonStars,
            title: 'Default sleep timer',
            value: timer,
            onSelected: (value) => settings.setDefaultSleepTimer(
              value == Duration.zero ? null : value,
            ),
            options: [
              (value: Duration.zero, label: 'Off', icon: null),
              for (final m in [15, 30, 45, 60])
                (value: Duration(minutes: m), label: '$m min', icon: null),
            ],
          ),
        ),
        BlocSelector<SettingsCubit, SettingsState, double>(
          selector: (state) => state.playbackSpeed,
          builder: (context, speed) => SettingsDropdownTile<double>(
            icon: PhosphorIconsRegular.gauge,
            title: 'Playback speed',
            value: speed,
            onSelected: settings.setPlaybackSpeed,
            options: const [
              (value: 0.75, label: '0.75x', icon: null),
              (value: 1.0, label: '1.0x', icon: null),
              (value: 1.25, label: '1.25x', icon: null),
              (value: 1.5, label: '1.5x', icon: null),
            ],
          ),
        ),
        BlocSelector<SettingsCubit, SettingsState, bool>(
          selector: (state) => state.shakeToExtend,
          builder: (context, shake) => SettingsTile(
            icon: PhosphorIconsRegular.vibrate,
            title: 'Shake to extend sleep timer',
            subtitle: 'Adds 5 minutes',
            onTap: () => settings.setShakeToExtend(!shake),
            trailing: SquashSwitch(
              value: shake,
              onChanged: settings.setShakeToExtend,
            ),
          ),
        ),
        SettingsTile(
          icon: PhosphorIconsRegular.equalizer,
          title: 'Sound effects',
          subtitle: 'Equalizer and spatial sound',
          trailing: const Icon(PhosphorIconsRegular.caretRight),
          onTap: () => Navigator.of(context).push(EqualizerPage.route(context)),
        ),
      ],
    );
  }
}

enum _Download { always, wifi, off }

class _LyricsSection extends StatelessWidget {
  const _LyricsSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsCubit>();
    return SettingsSection(
      header: 'Lyrics',
      children: [
        BlocSelector<SettingsCubit, SettingsState, LyricsSize>(
          selector: (state) => state.lyricsSize,
          builder: (context, size) => SettingsDropdownTile<LyricsSize>(
            icon: PhosphorIconsRegular.textAa,
            title: 'Text size',
            value: size,
            onSelected: settings.setLyricsSize,
            options: const [
              (value: LyricsSize.small, label: 'S', icon: null),
              (value: LyricsSize.medium, label: 'M', icon: null),
              (value: LyricsSize.large, label: 'L', icon: null),
            ],
          ),
        ),
        BlocSelector<SettingsCubit, SettingsState, _Download>(
          selector: (state) => !state.autoDownloadLyrics
              ? _Download.off
              : state.lyricsWifiOnly
              ? _Download.wifi
              : _Download.always,
          builder: (context, download) => SettingsDropdownTile<_Download>(
            icon: PhosphorIconsRegular.downloadSimple,
            title: 'Download lyrics automatically',
            subtitle:
                'Sends song title, artist, album and length to lrclib.net',
            value: download,
            onSelected: (value) {
              settings.setAutoDownloadLyrics(value != _Download.off);
              settings.setLyricsWifiOnly(value == _Download.wifi);
            },
            options: const [
              (value: _Download.always, label: 'Always', icon: null),
              (value: _Download.wifi, label: 'Wi-Fi only', icon: null),
              (value: _Download.off, label: 'Off', icon: null),
            ],
          ),
        ),
      ],
    );
  }
}

class _AboutSection extends StatefulWidget {
  const _AboutSection();

  @override
  State<_AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<_AboutSection> {
  final _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      header: 'About',
      children: [
        FutureBuilder<PackageInfo>(
          future: _info,
          builder: (context, snapshot) => SettingsTile(
            icon: PhosphorIconsRegular.info,
            title: 'Version',
            trailing: Text(snapshot.data?.version ?? ''),
          ),
        ),
        SettingsTile(
          icon: PhosphorIconsFill.star,
          title: 'Rate MelodySky',
          // There is no store listing to open yet.
          onTap: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Rating opens once MelodySky is in the app stores.',
              ),
            ),
          ),
        ),
        SettingsTile(
          icon: PhosphorIconsRegular.shieldCheck,
          title: 'Privacy policy',
          onTap: () => showMotionDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Privacy policy'),
              content: const SelectableText(_privacyPolicyUrl),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
