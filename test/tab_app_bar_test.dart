import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/widgets/tab_app_bar.dart';

void main() {
  testWidgets('sideways, the title stays clear of the back button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: CustomScrollView(
          slivers: [
            TabAppBar(
              title: 'Demo',
              subtitle: '6 songs',
              leading: BackButton(),
            ),
          ],
        ),
      ),
    );
    final back = tester.getRect(find.byType(BackButton));
    expect(tester.getRect(find.text('Demo')).overlaps(back), isFalse);
  });

  for (final scale in const [1.0, 2.0]) {
    testWidgets('keeps only the title once scrolled, at text scale $scale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        const MaterialApp(
          home: CustomScrollView(
            slivers: [
              TabAppBar(
                title: 'Folders',
                subtitle: '2 folders · 7 songs',
                icon: PhosphorIconsRegular.folder,
              ),
              SliverToBoxAdapter(child: SizedBox(height: 2000)),
            ],
          ),
        ),
      );
      double subtitleOpacity() => tester
          .widget<Opacity>(
            find.ancestor(
              of: find.text('2 folders · 7 songs'),
              matching: find.byType(Opacity),
            ),
          )
          .opacity;

      expect(subtitleOpacity(), 1);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(subtitleOpacity(), 0);
      expect(tester.getSize(find.byType(AppBar)).height, kToolbarHeight);
      expect(find.text('Folders').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
