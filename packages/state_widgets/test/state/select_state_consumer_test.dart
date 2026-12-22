import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

void main() {
  group('StateConsumer.select', () {
    testWidgets('builds and listens only when the selected part changes', (
      tester,
    ) async {
      final TestSource<CombinedData> source = TestSource(const CombinedData());
      final List<String> buildStates = [];
      final List<String> listenerStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer.select(
            source: (_) => source,
            selector: (state) => state.query,
            listener: (_, query) => listenerStates.add(query),
            builder: (_, query, child) {
              buildStates.add(query);

              return Column(children: [Text('query: $query'), child!]);
            },
            child: const Text('child'),
          ),
        ),
      );

      source.state = source.state.copyWith(filter: 'fruit', data: ['apple']);
      await tester.pump();

      expect(buildStates, ['']);
      expect(listenerStates, isEmpty);

      source.state = source.state.copyWith(query: 'app');
      await tester.pump();

      expect(buildStates, ['', 'app']);
      expect(listenerStates, ['app']);
      expect(find.text('child'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      expect(source.hasSubscribers, isFalse);
    });

    testWidgets('passes the selected values to buildWhen and listenWhen', (
      tester,
    ) async {
      final CounterSource source = CounterSource();
      final List<(bool, bool)> buildWhenCalls = [];
      final List<(bool, bool)> listenWhenCalls = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer.select(
            source: (_) => source,
            selector: (count) => count.isEven,
            buildWhen: (previous, current) {
              buildWhenCalls.add((previous, current));
              return true;
            },
            listenWhen: (previous, current) {
              listenWhenCalls.add((previous, current));
              return true;
            },
            callListenerOnInit: true,
            listener: (_, _) {},
            builder: (_, isEven, _) => Text('even: $isEven'),
          ),
        ),
      );

      source.increment();
      await tester.pump();

      expect(buildWhenCalls, [(true, false)]);
      expect(listenWhenCalls, [(true, false)]);
      expect(find.text('even: false'), findsOneWidget);
    });

    testWidgets('overrides debugFillProperties', (tester) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final CounterSource counter = CounterSource();

      StateConsumer.select(
        source: (_) => counter,
        selector: (count) => count.isEven,
        listener: (context, isEven) {},
        builder: (context, isEven, child) => const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));
      expect(
        description,
        containsAll(['has selector', 'has builder', 'has listener']),
      );
    });
  });
}
