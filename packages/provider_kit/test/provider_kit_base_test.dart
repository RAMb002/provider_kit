import 'package:flutter_test/flutter_test.dart';
import 'package:provider_kit/provider_kit_base.dart';

import 'helpers/test_notifiers.dart';

void main() {
  test('exports the base of every notifier', () {
    final CounterNotifier counter = CounterNotifier();
    addTearDown(counter.dispose);

    expect(counter, isA<NotifierBase<int>>());
  });
}
