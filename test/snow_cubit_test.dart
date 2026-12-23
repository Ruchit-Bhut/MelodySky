import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/features/christmas/cubit/snow_cubit.dart';

void main() {
  test(
    'snow builds up, the truck comes when it is deep, then it starts again',
    () async {
      final cubit = SnowCubit(
        fillTime: const Duration(seconds: 2),
        plowTime: const Duration(milliseconds: 10),
      );
      addTearDown(cubit.close);
      cubit.tick();
      expect(cubit.state.depth, closeTo(0.05, 0.001));
      expect(cubit.state.plowing, isFalse);
      for (var i = 0; i < 19; i++) {
        cubit.tick();
      }
      expect(cubit.state, const SnowState(depth: 1, plowing: true));
      cubit.tick(); // no more snow while the truck is out
      expect(cubit.state.depth, 1);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(cubit.state, const SnowState());
      cubit.tick();
      expect(cubit.state.depth, greaterThan(0));
    },
  );
}
