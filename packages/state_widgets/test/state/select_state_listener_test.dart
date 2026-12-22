import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

void main() {
  group('StateListener.select', () {
    testWidgets('listens only when the selected part changes', (tester) async {
      final TestSource<CombinedData> source = TestSource(const CombinedData());
      final List<String> listenerStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateListener.select(
            source: (_) => source,
            selector: (state) => state.query,
            listener: (_, query) => listenerStates.add(query),
            child: const Text('child'),
          ),
        ),
      );

      source.state = source.state.copyWith(filter: 'fruit', data: ['apple']);
      await tester.pump();

      expect(listenerStates, isEmpty);

      source.state = source.state.copyWith(query: 'app');
      await tester.pump();

      expect(listenerStates, ['app']);
      expect(find.text('child'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      expect(source.hasSubscribers, isFalse);
    });

    testWidgets('passes the selected values to listenWhen', (tester) async {
      final CounterSource source = CounterSource();
      final List<(bool, bool)> listenWhenCalls = [];
      final List<bool> listenerStates = [];

      await tester.pumpWidget(
        StateListener.select(
          source: (_) => source,
          selector: (count) => count.isEven,
          listenWhen: (previous, current) {
            listenWhenCalls.add((previous, current));
            return current;
          },
          listener: (_, isEven) => listenerStates.add(isEven),
          child: const SizedBox(),
        ),
      );

      source.increment();
      source.increment();
      await tester.pump();

      expect(listenWhenCalls, [(true, false), (false, true)]);
      expect(listenerStates, [true]);
    });

    testWidgets('calls the listener with the initial selected value', (
      tester,
    ) async {
      final CounterSource source = CounterSource(3);
      final List<bool> listenerStates = [];

      await tester.pumpWidget(
        StateListener.select(
          source: (_) => source,
          selector: (count) => count.isEven,
          callListenerOnInit: true,
          listener: (_, isEven) => listenerStates.add(isEven),
          child: const SizedBox(),
        ),
      );
      await tester.pump();

      expect(listenerStates, [false]);
    });

    testWidgets('overrides debugFillProperties', (tester) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final CounterSource counter = CounterSource();

      StateListener.select(
        source: (_) => counter,
        selector: (count) => count.isEven,
        listener: (context, isEven) {},
        child: const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));
      expect(description, containsAll(['has selector', 'has listener']));
    });
  });
}
