import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/widgets/origin_menu.dart';
import 'package:melodysky/core/widgets/squash_switch.dart';

void main() {
  testWidgets('the squash switch reports the new value on a tap', (
    tester,
  ) async {
    bool? seen;
    var on = false;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, set) => Scaffold(
            body: SquashSwitch(
              value: on,
              onChanged: (v) => set(() {
                on = v;
                seen = v;
              }),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(SquashSwitch));
    await tester.pumpAndSettle();
    expect(seen, isTrue);
  });

  testWidgets('a disabled squash switch ignores taps', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SquashSwitch(value: false, onChanged: null)),
      ),
    );
    await tester.tap(find.byType(SquashSwitch));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the origin menu opens, picks a value and closes', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: OriginMenuButton<String>(
              tooltip: 'More',
              onSelected: (v) => picked = v,
              items: const [
                OriginMenuItem('a', 'First'),
                OriginMenuItem('b', 'Second', selected: true),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);
    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    expect(picked, 'b');
    expect(find.text('First'), findsNothing);
  });
}
