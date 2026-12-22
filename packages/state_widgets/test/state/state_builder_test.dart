import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

const Key themeKey = Key('theme');

class ThemeApp extends StatelessWidget {
  const ThemeApp({super.key, required this.theme, required this.onBuild});

  final TestSource<String> theme;
  final VoidCallback onBuild;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: StateBuilder<String>(
        source: (_) => theme,
        builder: (context, theme, child) {
          onBuild();
          return Text(theme, key: themeKey);
        },
      ),
    );
  }
}

void main() {
  group('StateBuilder', () {
    testWidgets('passes initial state to widget', (tester) async {
      final TestSource<String> theme = TestSource('light');
      int numBuilds = 0;
      await tester.pumpWidget(
        ThemeApp(theme: theme, onBuild: () => numBuilds++),
      );

      expect(tester.widget<Text>(find.byKey(themeKey)).data, 'light');
      expect(numBuilds, 1);
    });

    testWidgets('receives events and sends state updates to widget', (
      tester,
    ) async {
      final TestSource<String> theme = TestSource('light');
      int numBuilds = 0;
      await tester.pumpWidget(
        ThemeApp(theme: theme, onBuild: () => numBuilds++),
      );

      theme.state = 'dark';
      await tester.pump();

      expect(tester.widget<Text>(find.byKey(themeKey)).data, 'dark');
      expect(numBuilds, 2);
    });

    testWidgets('forwards buildWhen to filter widget updates', (tester) async {
      final CounterSource source = CounterSource();
      final List<int> states = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder<int>(
            source: (_) => source,
            buildWhen: (_, current) => current.isEven,
            builder: (_, state, _) {
              states.add(state);
              return Text('State: $state');
            },
          ),
        ),
      );

      expect(states, [0]);
      expect(find.text('State: 0'), findsOneWidget);

      // Odd state: buildWhen rejects it.
      source.increment();
      await tester.pump();

      expect(states, [0]);
      expect(find.text('State: 0'), findsOneWidget);

      // Even state: buildWhen accepts it.
      source.increment();
      await tester.pump();

      expect(states, [0, 2]);
      expect(find.text('State: 2'), findsOneWidget);
    });

    testWidgets(
      'preserves child across state updates and does not rebuild it',
      (tester) async {
        int builderBuildCount = 0;
        int childBuildCount = 0;
        final CounterSource counter = CounterSource();

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: StateBuilder<int>(
              source: (_) => counter,
              child: StatefulBuilder(
                builder: (context, setChildState) {
                  childBuildCount++;
                  return const Text('Static Child');
                },
              ),
              builder: (context, state, child) {
                builderBuildCount++;
                return Column(children: [Text('State: $state'), child!]);
              },
            ),
          ),
        );

        expect(find.text('State: 0'), findsOneWidget);
        expect(find.text('Static Child'), findsOneWidget);
        expect(builderBuildCount, 1);
        expect(childBuildCount, 1);

        counter.increment();
        await tester.pump();

        expect(find.text('State: 1'), findsOneWidget);
        expect(find.text('Static Child'), findsOneWidget);

        expect(builderBuildCount, 2);

        expect(childBuildCount, 1);
      },
    );

    testWidgets('shows latest state instead of initial state', (tester) async {
      final TestSource<String> theme = TestSource('light')..state = 'dark';

      int numBuilds = 0;
      await tester.pumpWidget(
        ThemeApp(theme: theme, onBuild: () => numBuilds++),
      );

      expect(tester.widget<Text>(find.byKey(themeKey)).data, 'dark');
      expect(numBuilds, 1);
    });

    testWidgets('switches to a new source when the source parameter changes', (
      tester,
    ) async {
      final CounterSource first = CounterSource();
      final CounterSource second = CounterSource(10);

      Widget buildFrame(CounterSource source) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder(
            source: (_) => source,
            builder: (_, state, _) => Text('State: $state'),
          ),
        );
      }

      await tester.pumpWidget(buildFrame(first));
      expect(find.text('State: 0'), findsOneWidget);

      await tester.pumpWidget(buildFrame(second));
      expect(find.text('State: 10'), findsOneWidget);
      expect(first.hasSubscribers, isFalse);

      first.increment();
      await tester.pump();
      expect(find.text('State: 10'), findsOneWidget);

      second.increment();
      await tester.pump();
      expect(find.text('State: 11'), findsOneWidget);
    });

    testWidgets('overrides debugFillProperties', (tester) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final CounterSource counter = CounterSource();

      StateBuilder<int>(
        source: (_) => counter,
        builder: (context, state, child) => const SizedBox(),
        buildWhen: (previous, current) => previous != current,
        child: const Text('Static Child'),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));

      expect(description, contains('has builder'));

      expect(description, contains('has buildWhen'));

      expect(description.any((e) => e.startsWith('child: Text')), isTrue);
    });
  });
}
