import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce/hive.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'core/repositories/device_library.dart';
import 'core/repositories/music_player_handler.dart';
import 'core/repositories/music_repository.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/motion.dart';
import 'core/theme/smooth_scroll.dart';
import 'features/equalizer/cubit/equalizer_cubit.dart';
import 'features/favorites/cubit/favorites_cubit.dart';
import 'features/history/cubit/history_cubit.dart';
import 'features/history/data/play_history.dart';
import 'features/home_widget/cubit/home_widget_cubit.dart';
import 'features/home_widget/data/widget_platform.dart';
import 'features/home_widget/data/widget_sync.dart';
import 'features/library/cubit/library_cubit.dart';
import 'features/lyrics/data/lrclib_client.dart';
import 'features/lyrics/data/lyrics_repository.dart';
import 'features/player/bloc/player_bloc.dart';
import 'features/player/bloc/player_event.dart';
import 'features/player/cubit/player_launch_cubit.dart';
import 'features/playlists/cubit/playlists_cubit.dart';
import 'features/search/cubit/recent_searches_cubit.dart';
import 'features/settings/cubit/settings_cubit.dart';
import 'features/albums/cubit/albums_cubit.dart';
import 'features/festival/cubit/festival_cubit.dart';
import 'features/cast/cubit/cast_cubit.dart';
import 'features/cast/data/cast_backend.dart';
import 'features/cast/data/dlna_backend.dart';
import 'features/live_activity/data/live_activity_service.dart';
import 'features/listen_together/cubit/listen_together_cubit.dart';
import 'features/listen_together/data/guest_session.dart';
import 'features/memories/cubit/memories_cubit.dart';
import 'features/memories/data/memory_store.dart';
import 'features/practice/cubit/practice_cubit.dart';
import 'features/festival/models/festival.dart';
import 'features/gestures/cubit/gesture_cubit.dart';
import 'features/time_of_day/cubit/time_of_day_cubit.dart';
import 'features/vinyl_crackle/cubit/vinyl_crackle_cubit.dart';
import 'features/vinyl_crackle/data/crackle_engine.dart';
import 'features/settings/cubit/settings_state.dart';
import 'features/splash/cubit/splash_cubit.dart';
import 'features/splash/cubit/splash_state.dart';
import 'features/splash/view/splash_intro_page.dart';
import 'features/shell/cubit/nav_cubit.dart';
import 'features/shell/view/app_shell.dart';
import 'features/sleep_timer/cubit/sleep_timer_cubit.dart';
import 'features/spatial_sound/cubit/spatial_sound_cubit.dart';
import 'features/spatial_sound/data/spatial_sound_platform.dart';
import 'features/tags/cubit/tag_batch_cubit.dart';
import 'features/tags/data/tag_repository.dart';
import 'features/wrapped/cubit/wrapped_banner_cubit.dart';

Future<void> main() async {
  // The native launch screen stays up until the first frame is ready.
  FlutterNativeSplash.preserve(
    widgetsBinding: WidgetsFlutterBinding.ensureInitialized(),
  );
  final directory = await getApplicationSupportDirectory();
  // Cast is optional: without Play services the app still works.
  await ChromecastBackend.init().catchError((Object _) {});
  HydratedBloc.storage = await HydratedStorage.build(
    storageDirectory: HydratedStorageDirectory(directory.path),
  );
  // A device that cannot answer keeps the effects.
  final lowRam = await const DeviceLibrary().isLowRamDevice().catchError(
    (Object _) => false,
  );
  final settings = SettingsCubit(lowRamDevice: lowRam);

  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
  final player = await AudioService.init(
    builder: () => MusicPlayerHandler(
      const DeviceLibrary(),
      () => (
        minDuration: settings.state.minSongDuration,
        excludedFolders: settings.state.excludedFolders,
        hiddenSongs: settings.state.hiddenSongs,
      ),
    ),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.example.melodysky.audio',
      androidNotificationChannelName: 'Music playback',
      // Paused, the notification can be swiped away, so it never gets stuck
      // if Android closes the app.
      androidNotificationOngoing: false,
    ),
  );
  if (Platform.isIOS) {
    // The Dynamic Island and lock screen; Android has only its media card.
    final island = LiveActivityService(player)..start();
    AppLifecycleListener(onResume: island.resume);
  } else if (Platform.isAndroid) {
    // Android 13+ shows the media card only once notifications are allowed;
    // asked when the first song plays.
    unawaited(
      player.isPlaying
          .firstWhere((playing) => playing)
          .then((_) => const DeviceLibrary().requestNotifications()),
    );
  }
  const device = DeviceLibrary();
  final lyrics = LyricsRepository(
    box: await Hive.openBox<dynamic>('lyrics', path: directory.path),
    client: LrcLibClient(),
    isOnWifi: device.isOnWifi,
    // Android songs have a file to read; iOS keeps lyrics in its library.
    embedded: (song) => song.path == null
        ? device.lyrics(song.id)
        : LyricsRepository.readTagLyrics(song),
  );
  // Here, not in a screen: the service runs on after the app is swiped away.
  if (Platform.isAndroid) WidgetSync(player, const WidgetPlatform()).start();
  final history = PlayHistory(
    await Hive.openBox<dynamic>('history', path: directory.path),
  );
  final tags = TagRepository(
    await Hive.openBox<dynamic>('tagUndo', path: directory.path),
  );
  final source = LaunchSource.parse(
    await device.launchSource().catchError((Object _) => 'normal'),
  );
  final intro = SplashCubit.playsIntro(
    enabled: settings.state.startupAnimation,
    source: source,
  );
  runApp(
    MyApp(
      tags: tags,
      homeWidget: Platform.isAndroid ? const WidgetPlatform() : null,
      repository: player,
      settings: settings,
      lyrics: lyrics,
      history: history,
      splash: intro,
      practice: await Hive.openBox<dynamic>('practice', path: directory.path),
      memories: MemoryStore(
        box: await Hive.openBox<dynamic>('memories', path: directory.path),
        photos: Directory('${directory.path}/memory_photos'),
      ),
      festivals: Festival.parse(
        await rootBundle
            .loadString('assets/festivals.json')
            .catchError((Object _) => ''),
      ),
    ),
  );
  // Without the intro, the first frame of the app itself ends it.
  if (!intro) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => FlutterNativeSplash.remove(),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.repository,
    required this.settings,
    required this.lyrics,
    required this.history,
    this.spatial = const SpatialSoundPlatform(),
    this.tags = const TagRepository(),
    this.homeWidget,
    this.splash = false,
    this.festivals = const [],
    this.practice,
    this.memories,
    this.castBackend,
  });

  /// From `assets/festivals.json`.
  final List<Festival> festivals;

  /// Null where there are no home screen widgets.
  final WidgetPlatform? homeWidget;

  final TagRepository tags;

  /// Whether the animated splash plays first.
  final bool splash;

  final SpatialSoundPlatform spatial;
  final LyricsRepository lyrics;
  final PlayHistory history;

  /// Saved practice loops.
  final Box<dynamic>? practice;

  /// Memories and their photos; session-only when null.
  final MemoryStore? memories;
  final CastBackend? castBackend;

  final MusicRepository repository;
  final SettingsCubit settings;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: settings),
        BlocProvider(
          create: (_) =>
              PlayerBloc(repository, settings)..add(const PlayerStarted()),
        ),
        BlocProvider(create: (_) => LibraryCubit(repository, settings)),
        if (homeWidget case final platform?)
          // Not lazy, so a tap that opened the app is not missed.
          BlocProvider(
            lazy: false,
            create: (context) =>
                HomeWidgetCubit(platform, context.read<PlayerBloc>()),
          ),
        BlocProvider(create: (_) => FavoritesCubit()),
        // Above the navigator, so every page can open the player.
        BlocProvider(create: (_) => NavCubit()),
        BlocProvider(create: (_) => PlayerLaunchCubit()),
        BlocProvider(create: (_) => PlaylistsCubit()),
        BlocProvider(create: (_) => RecentSearchesCubit()),
        // Both start with the app: saved effects and the default timer.
        BlocProvider(lazy: false, create: (_) => EqualizerCubit(repository)),
        BlocProvider(
          lazy: false,
          create: (_) => SpatialSoundCubit(repository, spatial),
        ),
        BlocProvider(
          lazy: false,
          create: (_) => VinylCrackleCubit(repository, JustAudioCrackle()),
        ),
        BlocProvider(
          lazy: false,
          create: (context) => SleepTimerCubit(
            repository,
            context.read<PlayerBloc>(),
            settings,
            shakes: const DeviceLibrary().shakes,
          ),
        ),
        // Not lazy, so listening is recorded before Home asks for it.
        BlocProvider(
          lazy: false,
          create: (_) => HistoryCubit(repository, history: history),
        ),
        BlocProvider(create: (_) => WrappedBannerCubit(history)),
        BlocProvider(create: (_) => TimeOfDayCubit()),
        BlocProvider(
          create: (_) => CastCubit(
            repository,
            castBackend ??
                CompositeBackend({
                  'cast': ChromecastBackend(),
                  'dlna': DlnaBackend(),
                }),
            localIp: () => NetworkInfo().getWifiIP(),
          ),
        ),
        BlocProvider(
          create: (_) => ListenTogetherCubit(
            repository,
            localIp: () => NetworkInfo().getWifiIP(),
            newPlayer: JustAudioGuestPlayer.new,
          ),
        ),
        BlocProvider(create: (_) => MemoriesCubit(memories ?? MemoryStore())),
        BlocProvider(
          create: (context) => PracticeCubit(
            repository,
            practice,
            normalSpeed: () =>
                context.read<SettingsCubit>().state.playbackSpeed,
          ),
        ),
        BlocProvider(
          create: (context) => AlbumsCubit(
            context.read<LibraryCubit>(),
            context.read<HistoryCubit>(),
          ),
        ),
        BlocProvider(
          create: (context) =>
              FestivalCubit(festivals, context.read<SettingsCubit>(), history),
        ),
        BlocProvider(
          lazy: false,
          create: (_) => GestureCubit(
            repository,
            faceUp: () => accelerometerEventStream(
              samplingPeriod: SensorInterval.uiInterval,
            ).map((e) => e.z),
            shakes: const DeviceLibrary().shakes,
          ),
        ),
        // App wide, so a batch can still be undone after its page closes.
        BlocProvider(
          create: (context) =>
              TagBatchCubit(tags, repository, context.read<LibraryCubit>()),
        ),
      ],
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: lyrics),
          RepositoryProvider.value(value: tags),
          RepositoryProvider.value(value: history),
          RepositoryProvider.value(value: repository),
        ],
        child: BlocBuilder<SettingsCubit, SettingsState>(
          buildWhen: (previous, current) =>
              previous.themeMode != current.themeMode ||
              previous.amoledBlack != current.amoledBlack,
          builder: (context, state) => MaterialApp(
            title: 'MelodySky',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const SmoothScroll(),
            theme: AppTheme.light,
            darkTheme: AppTheme.dark(amoled: state.amoledBlack),
            themeMode: switch (state.themeMode) {
              AppThemeMode.system => ThemeMode.system,
              AppThemeMode.light => ThemeMode.light,
              AppThemeMode.dark => ThemeMode.dark,
            },
            themeAnimationDuration: Motion.of(context).theme,
            themeAnimationCurve: Motion.standard,
            builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: _systemBars(Theme.of(context)),
              child: _ClearOfCutouts(child: child!),
            ),
            home: splash
                ? const SplashIntroPage(intro: true, child: AppShell())
                : const AppShell(),
          ),
        ),
      ),
    );
  }

  static SystemUiOverlayStyle _systemBars(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    final icons = isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      // iOS names the brightness of the bar, not of its icons.
      statusBarBrightness: theme.brightness,
      systemNavigationBarColor: theme.scaffoldBackgroundColor,
      systemNavigationBarIconBrightness: icons,
    );
  }
}

/// Keeps every page out from under a camera cutout or side bar when the phone
/// is sideways. The tree is the same both ways, so rotating loses nothing.
class _ClearOfCutouts extends StatelessWidget {
  const _ClearOfCutouts({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sides = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: EdgeInsets.only(left: sides.left, right: sides.right),
        child: MediaQuery.removePadding(
          context: context,
          removeLeft: true,
          removeRight: true,
          child: child,
        ),
      ),
    );
  }
}
