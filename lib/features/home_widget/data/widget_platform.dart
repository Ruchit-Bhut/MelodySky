import 'dart:io';

import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/widget_label.dart';

/// The Android home screen widgets, drawn by Widgets.kt.
class WidgetPlatform {
  const WidgetPlatform();

  static const _providers = ['SmallWidget', 'MediumWidget', 'LargeWidget'];

  /// What was tapped on a widget, when that opened or resumed the app.
  Stream<Uri?> get taps async* {
    yield await HomeWidget.initiallyLaunchedFromHomeWidget();
    yield* HomeWidget.widgetClicked;
  }

  /// Saves the record's label as a picture and returns its path.
  Future<String> renderLabel(Widget label) async {
    // A new name each time: a widget does not reload an address it has shown.
    final path = await HomeWidget.renderFlutterWidget(
      label,
      key: 'label_${DateTime.now().millisecondsSinceEpoch}',
      logicalSize: const Size.square(WidgetLabel.size),
      pixelRatio: 1,
    );
    // The one before is kept: a widget may still be reading it.
    final old = [
      for (final file in File(path).parent.listSync())
        if (file.uri.pathSegments.last.startsWith('label_') &&
            file.path != path)
          file,
    ]..sort((a, b) => b.path.compareTo(a.path));
    for (final file in old.skip(1)) {
      await file.delete();
    }
    return path;
  }

  /// Saves what to show and redraws every widget. A null [title] leaves the
  /// last song in place.
  Future<void> show({
    required bool playing,
    required String? title,
    required String? artist,
    required String? label,
    required List<String> next,
  }) async {
    Future<void> save<T>(String key, T? value) =>
        HomeWidget.saveWidgetData<T>(key, value);
    await save<bool>('playing', playing);
    // "Playing" only counts while the process that said so is alive.
    await save<int>('pid', pid);
    if (title != null) {
      await save<String>('title', title);
      await save<String>('artist', artist);
      await save<String>('label', label);
      await save<String>('next0', next.elementAtOrNull(0));
      await save<String>('next1', next.elementAtOrNull(1));
    }
    for (final name in _providers) {
      await HomeWidget.updateWidget(
        qualifiedAndroidName: 'com.example.melodysky.$name',
      );
    }
  }
}
