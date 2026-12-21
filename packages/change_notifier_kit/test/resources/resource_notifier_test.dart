import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('ResourceNotifier', () {
    test('extends ChangeNotifier', () {
      final _TestResourceNotifier notifier = _TestResourceNotifier();

      expect(notifier, isA<ChangeNotifier>());

      notifier.dispose();
    });

    test('provides ChangeNotifierKit resource APIs', () {
      final _TestResourceNotifier notifier = _TestResourceNotifier();

      final StateField<int> field = notifier.testField;
      final Mutation<bool> mutation = notifier.testMutation;
      final MutationGroup<bool> mutationGroup = notifier.testMutationGroup;
      final Debounce debounce = notifier.testDebounce;
      final Throttle throttle = notifier.testThrottle;

      expect(field, isA<StateField<int>>());
      expect(mutation, isA<Mutation<bool>>());
      expect(mutationGroup, isA<MutationGroup<bool>>());
      expect(debounce, isA<Debounce>());
      expect(throttle, isA<Throttle>());

      notifier.dispose();
    });

    test('disposes owned resources when notifier is disposed', () {
      final _TestResourceNotifier notifier = _TestResourceNotifier();

      final StateField<int> field = notifier.testField;

      notifier.dispose();

      expect(() => field.addListener(() {}), throwsA(isA<FlutterError>()));
    });
  });
}

class _TestResourceNotifier extends ResourceNotifier {
  late final StateField<int> testField = stateField(0);
  late final Mutation<bool> testMutation = mutation();
  late final MutationGroup<bool> testMutationGroup = mutationGroup();
  late final Debounce testDebounce = debounce();
  late final Throttle testThrottle = throttle();
}
