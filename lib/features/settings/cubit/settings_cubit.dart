import 'package:hydrated_bloc/hydrated_bloc.dart';

import 'settings_state.dart';

class SettingsCubit extends HydratedCubit<SettingsState> {
  SettingsCubit({this.lowRamDevice = false})
    : super(SettingsState(reduceEffects: lowRamDevice));

  final bool lowRamDevice;

  void setLyricsSize(LyricsSize size) => emit(state.copyWith(lyricsSize: size));

  void setAutoDownloadLyrics(bool value) =>
      emit(state.copyWith(autoDownloadLyrics: value));

  void setLyricsWifiOnly(bool value) =>
      emit(state.copyWith(lyricsWifiOnly: value));

  void setShakeToExtend(bool value) =>
      emit(state.copyWith(shakeToExtend: value));

  void setScratchToSeek(bool value) =>
      emit(state.copyWith(scratchToSeek: value));

  void setBackgroundGlow(bool value) =>
      emit(state.copyWith(backgroundGlow: value));

  void setFollowTimeOfDay(bool value) =>
      emit(state.copyWith(followTimeOfDay: value));

  void setAlbumShelf(bool value) => emit(state.copyWith(albumShelf: value));

  void setFestivalDecorations(bool value) =>
      emit(state.copyWith(festivalDecorations: value));

  void setFestivalEnabled(String id, bool enabled) => emit(
    state.copyWith(
      disabledFestivals: [
        for (final other in state.disabledFestivals)
          if (other != id) other,
        if (!enabled) id,
      ],
    ),
  );

  void setStartupAnimation(bool value) =>
      emit(state.copyWith(startupAnimation: value));

  void setReduceEffects(bool value) =>
      emit(state.copyWith(reduceEffects: value));

  void setThemeMode(AppThemeMode mode) => emit(state.copyWith(themeMode: mode));

  void toggleAmoled() => emit(state.copyWith(amoledBlack: !state.amoledBlack));

  void setMinSongDuration(Duration duration) =>
      emit(state.copyWith(minSongDuration: duration));

  void addExcludedFolder(String folder) {
    if (state.excludedFolders.contains(folder)) return;
    emit(state.copyWith(excludedFolders: [...state.excludedFolders, folder]));
  }

  void removeExcludedFolder(String folder) => emit(
    state.copyWith(
      excludedFolders: [
        for (final other in state.excludedFolders)
          if (other != folder) other,
      ],
    ),
  );

  void hideSong(String id) {
    if (state.hiddenSongs.contains(id)) return;
    emit(state.copyWith(hiddenSongs: [...state.hiddenSongs, id]));
  }

  void showSong(String id) => emit(
    state.copyWith(
      hiddenSongs: [
        for (final other in state.hiddenSongs)
          if (other != id) other,
      ],
    ),
  );

  void showHiddenSongs() => emit(state.copyWith(hiddenSongs: const []));

  void setGapless(bool value) => emit(state.copyWith(gaplessPlayback: value));

  void setDefaultSleepTimer(Duration? timer) =>
      emit(state.copyWith(defaultSleepTimer: () => timer));

  void setPlaybackSpeed(double speed) =>
      emit(state.copyWith(playbackSpeed: speed));

  @override
  SettingsState fromJson(Map<String, dynamic> json) =>
      SettingsState.fromJson(json, lowRamDevice: lowRamDevice);

  @override
  Map<String, dynamic> toJson(SettingsState state) => state.toJson();
}
