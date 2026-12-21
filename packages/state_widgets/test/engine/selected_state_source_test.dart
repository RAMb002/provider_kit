import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/src/engine/selected_state_source.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

void main() {
  group('SelectedStateSource', () {
    test('exposes the selected part of the current state', () {
      final TestSource<CombinedData> source = TestSource(
        const CombinedData(query: 'app'),
      );
      final SelectedStateSource<CombinedData, String> selected =
          SelectedStateSource(source, (state) => state.query);

      expect(selected.state, 'app');

      source.state = source.state.copyWith(query: 'apple');

      expect(selected.state, 'apple');
    });

    test('notifies with the selected part, and cancels on the source', () {
      final TestSource<CombinedData> source = TestSource(const CombinedData());
      final SelectedStateSource<CombinedData, String> selected =
          SelectedStateSource(source, (state) => state.query);
      final List<String> states = [];

      final StateSubscription subscription = selected.subscribe(states.add);
      source.state = source.state.copyWith(query: 'app');

      expect(states, ['app']);
      expect(source.subscriberCount, 1);

      subscription.cancel();

      expect(source.hasSubscribers, isFalse);
    });
  });
}
