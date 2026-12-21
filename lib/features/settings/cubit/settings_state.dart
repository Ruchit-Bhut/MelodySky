import 'package:equatable/equatable.dart';

enum AppThemeMode { system, light, dark }

enum LyricsSize {
  small(20),
  medium(24),
  large(28);

  const LyricsSize(this.fontSize);
  final double fontSize;
}

class SettingsState extends Equatable {
  const SettingsState({
    this.themeMode = AppThemeMode.system,
    this.amoledBlack = false,
    this.minSongDuration = const Duration(seconds: 30),
    this.excludedFolders = const [],
    this.hiddenSongs = const [],
    this.gaplessPlayback = true,
    this.defaultSleepTimer,
    this.playbackSpeed = 1.0,
    this.reduceEffects = false,
    this.lyricsSize = LyricsSize.medium,
    this.autoDownloadLyrics = true,
    this.lyricsWifiOnly = false,
    this.shakeToExtend = false,
    this.scratchToSeek = false,
    this.backgroundGlow = true,
    this.followTimeOfDay = true,
    this.festivalDecorations = true,
    this.albumShelf = false,
    this.disabledFestivals = const [],
    this.startupAnimation = true,
  });

  /// Missing or unreadable values fall back to the defaults.
  factory SettingsState.fromJson(
    Map<String, dynamic> json, {
    bool lowRamDevice = false,
  }) {
    const defaults = SettingsState();
    final reduce = json['reduceEffects'];
    final seconds = json['minSongSeconds'];
    final folders = json['excludedFolders'];
    final hidden = json['hiddenSongs'];
    final sleep = json['sleepMinutes'];
    final speed = json['playbackSpeed'];
    return SettingsState(
      themeMode:
          AppThemeMode.values.asNameMap()[json['themeMode']] ??
          defaults.themeMode,
      amoledBlack: json['amoledBlack'] == true,
      minSongDuration: seconds is int
          ? Duration(seconds: seconds)
          : defaults.minSongDuration,
      excludedFolders: folders is List
          ? folders.whereType<String>().toList()
          : defaults.excludedFolders,
      hiddenSongs: hidden is List
          ? hidden.whereType<String>().toList()
          : defaults.hiddenSongs,
      gaplessPlayback: json['gaplessPlayback'] != false,
      defaultSleepTimer: sleep is int ? Duration(minutes: sleep) : null,
      playbackSpeed: speed is num ? speed.toDouble() : defaults.playbackSpeed,
      reduceEffects: reduce is bool ? reduce : lowRamDevice,
      lyricsSize:
          LyricsSize.values.asNameMap()[json['lyricsSize']] ??
          defaults.lyricsSize,
      autoDownloadLyrics: json['autoDownloadLyrics'] != false,
      lyricsWifiOnly: json['lyricsWifiOnly'] == true,
      shakeToExtend: json['shakeToExtend'] == true,
      scratchToSeek: json['scratchToSeek'] == true,
      backgroundGlow: json['backgroundGlow'] != false,
      followTimeOfDay: json['followTimeOfDay'] != false,
      festivalDecorations: json['festivalDecorations'] != false,
      albumShelf: json['albumShelf'] == true,
      disabledFestivals: json['disabledFestivals'] is List
          ? (json['disabledFestivals'] as List).whereType<String>().toList()
          : defaults.disabledFestivals,
      startupAnimation: json['startupAnimation'] != false,
    );
  }

  final AppThemeMode themeMode;

  /// Only used while the resolved theme is dark.
  final bool amoledBlack;
  final Duration minSongDuration;
  final List<String> excludedFolders;

  /// Ids of single songs left out of the library.
  final List<String> hiddenSongs;
  final bool gaplessPlayback;

  /// Null means off.
  final Duration? defaultSleepTimer;
  final double playbackSpeed;

  /// Turns off blur. On by default on low-memory devices.
  final bool reduceEffects;
  final LyricsSize lyricsSize;
  final bool autoDownloadLyrics;

  /// Only limits automatic downloads.
  final bool lyricsWifiOnly;

  /// Shaking the phone adds 5 minutes to the sleep timer.
  final bool shakeToExtend;

  /// Turning the record with a finger moves through the song.
  final bool scratchToSeek;

  /// Soft coloured light at the top of the main screens.
  final bool backgroundGlow;

  /// The lights change with the time of day; off keeps them at Dusk.
  final bool followTimeOfDay;

  /// Festival touches on Home and the record; off hides them all.
  final bool festivalDecorations;

  /// Albums on shelves instead of a grid.
  final bool albumShelf;

  /// Ids of festivals the user turned off.
  final List<String> disabledFestivals;

  /// The animated intro on a cold start.
  final bool startupAnimation;

  SettingsState copyWith({
    AppThemeMode? themeMode,
    bool? amoledBlack,
    Duration? minSongDuration,
    List<String>? excludedFolders,
    List<String>? hiddenSongs,
    bool? gaplessPlayback,
    Duration? Function()? defaultSleepTimer,
    double? playbackSpeed,
    bool? reduceEffects,
    LyricsSize? lyricsSize,
    bool? autoDownloadLyrics,
    bool? lyricsWifiOnly,
    bool? shakeToExtend,
    bool? scratchToSeek,
    bool? backgroundGlow,
    bool? followTimeOfDay,
    bool? festivalDecorations,
    bool? albumShelf,
    List<String>? disabledFestivals,
    bool? startupAnimation,
  }) => SettingsState(
    themeMode: themeMode ?? this.themeMode,
    amoledBlack: amoledBlack ?? this.amoledBlack,
    minSongDuration: minSongDuration ?? this.minSongDuration,
    excludedFolders: excludedFolders ?? this.excludedFolders,
    hiddenSongs: hiddenSongs ?? this.hiddenSongs,
    gaplessPlayback: gaplessPlayback ?? this.gaplessPlayback,
    defaultSleepTimer: defaultSleepTimer == null
        ? this.defaultSleepTimer
        : defaultSleepTimer(),
    playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    reduceEffects: reduceEffects ?? this.reduceEffects,
    lyricsSize: lyricsSize ?? this.lyricsSize,
    autoDownloadLyrics: autoDownloadLyrics ?? this.autoDownloadLyrics,
    lyricsWifiOnly: lyricsWifiOnly ?? this.lyricsWifiOnly,
    shakeToExtend: shakeToExtend ?? this.shakeToExtend,
    scratchToSeek: scratchToSeek ?? this.scratchToSeek,
    backgroundGlow: backgroundGlow ?? this.backgroundGlow,
    followTimeOfDay: followTimeOfDay ?? this.followTimeOfDay,
    festivalDecorations: festivalDecorations ?? this.festivalDecorations,
    albumShelf: albumShelf ?? this.albumShelf,
    disabledFestivals: disabledFestivals ?? this.disabledFestivals,
    startupAnimation: startupAnimation ?? this.startupAnimation,
  );

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'amoledBlack': amoledBlack,
    'minSongSeconds': minSongDuration.inSeconds,
    'excludedFolders': excludedFolders,
    'hiddenSongs': hiddenSongs,
    'gaplessPlayback': gaplessPlayback,
    'sleepMinutes': defaultSleepTimer?.inMinutes,
    'playbackSpeed': playbackSpeed,
    'reduceEffects': reduceEffects,
    'lyricsSize': lyricsSize.name,
    'autoDownloadLyrics': autoDownloadLyrics,
    'lyricsWifiOnly': lyricsWifiOnly,
    'shakeToExtend': shakeToExtend,
    'scratchToSeek': scratchToSeek,
    'backgroundGlow': backgroundGlow,
    'followTimeOfDay': followTimeOfDay,
    'festivalDecorations': festivalDecorations,
    'albumShelf': albumShelf,
    'disabledFestivals': disabledFestivals,
    'startupAnimation': startupAnimation,
  };

  @override
  List<Object?> get props => [
    themeMode,
    amoledBlack,
    minSongDuration,
    excludedFolders,
    hiddenSongs,
    gaplessPlayback,
    defaultSleepTimer,
    playbackSpeed,
    reduceEffects,
    lyricsSize,
    autoDownloadLyrics,
    lyricsWifiOnly,
    shakeToExtend,
    scratchToSeek,
    backgroundGlow,
    followTimeOfDay,
    festivalDecorations,
    albumShelf,
    disabledFestivals,
    startupAnimation,
  ];
}
