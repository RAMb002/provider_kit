import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

void main() {
  group('StateBuilder.select', () {
    testWidgets('rebuilds only when the selected part changes', (tester) async {
      final TestSource<CombinedData> source = TestSource(const CombinedData());
      final List<String> buildStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.select(
            source: (_) => source,
            selector: (state) => state.query,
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

      source.state = source.state.copyWith(query: 'app');
      await tester.pump();

      expect(buildStates, ['', 'app']);
      expect(find.text('query: app'), findsOneWidget);
      expect(find.text('child'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      expect(source.hasSubscribers, isFalse);
    });

    testWidgets('passes the selected values to buildWhen', (tester) async {
      final CounterSource source = CounterSource();
      final List<(bool, bool)> buildWhenCalls = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.select(
            source: (_) => source,
            selector: (count) => count.isEven,
            buildWhen: (previous, current) {
              buildWhenCalls.add((previous, current));
              return false;
            },
            builder: (_, isEven, _) => Text('even: $isEven'),
          ),
        ),
      );

      source.increment();
      await tester.pump();

      expect(buildWhenCalls, [(true, false)]);
      expect(find.text('even: true'), findsOneWidget);
    });

    testWidgets('selects from a new source when the source changes', (
      tester,
    ) async {
      final CounterSource first = CounterSource();
      final CounterSource second = CounterSource(5);

      Widget buildFrame(CounterSource source) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.select(
            source: (_) => source,
            selector: (count) => count * 10,
            builder: (_, value, _) => Text('value: $value'),
          ),
        );
      }

      await tester.pumpWidget(buildFrame(first));
      await tester.pumpWidget(buildFrame(second));

      expect(find.text('value: 50'), findsOneWidget);
      expect(first.hasSubscribers, isFalse);

      second.increment();
      await tester.pump();

      expect(find.text('value: 60'), findsOneWidget);
    });

    testWidgets('selects with the latest selector after a rebuild', (
      tester,
    ) async {
      final CounterSource source = CounterSource(2);

      Widget buildFrame(int factor) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.select(
            source: (_) => source,
            selector: (count) => count * factor,
            builder: (_, value, _) => Text('value: $value'),
          ),
        );
      }

      await tester.pumpWidget(buildFrame(1));
      await tester.pumpWidget(buildFrame(10));

      expect(find.text('value: 20'), findsOneWidget);

      source.increment();
      await tester.pump();

      expect(find.text('value: 30'), findsOneWidget);
      expect(source.subscriberCount, 1);
    });

    testWidgets('overrides debugFillProperties', (tester) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final CounterSource counter = CounterSource();

      StateBuilder.select(
        source: (_) => counter,
        selector: (count) => count.isEven,
        builder: (context, isEven, child) => const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));
      expect(description, containsAll(['has selector', 'has builder']));
    });
  });
}
