import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/widgets/collapsing_search_app_bar.dart';
import 'package:melodysky/features/search/data/search_scope.dart';

void main() {
  testWidgets('search and title move together without touching', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: CustomScrollView(
          controller: scroll,
          slivers: const [
            CollapsingSearchAppBar(
              title: 'Folders',
              subtitle: '2 folders',
              icon: PhosphorIconsRegular.folder,
              hint: 'Search folders',
              scope: SearchScope.folders,
            ),
            SliverToBoxAdapter(child: SizedBox(height: 2000)),
          ],
        ),
      ),
    );
    final pill = find.byType(Hero);
    var width = tester.getSize(pill).width;
    for (var offset = 12.0; offset <= 132; offset += 12) {
      scroll.jumpTo(offset);
      await tester.pump();
      // Narrower at every step, so it is still moving while the title is.
      expect(tester.getSize(pill).width, lessThan(width));
      width = tester.getSize(pill).width;
      expect(
        tester.getRect(pill).overlaps(tester.getRect(find.text('Folders'))),
        isFalse,
        reason: 'at $offset',
      );
    }
    expect(width, 40);
  });
}
