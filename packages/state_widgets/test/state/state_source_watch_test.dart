import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

Matcher _throwsWatchAssertion() {
  return throwsA(
    isA<AssertionError>().having(
      (error) => error.message,
      'message',
      contains('.watch can only be used inside the `source` callback'),
    ),
  );
}

void main() {
  group('StateSourceWatch', () {
    test('asserts when read outside a widget callback', () {
      final TestSource<int> source = TestSource(0);

      expect(() => source.watch, _throwsWatchAssertion());
    });

    testWidgets('asserts when read inside the builder of a StateBuilder', (
      tester,
    ) async {
      final TestSource<int> source = TestSource(0);
      final TestSource<int> other = TestSource(1);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder<int>(
            source: (_) => source,
            builder: (_, value, _) => Text('$value ${other.watch}'),
          ),
        ),
      );

      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (error) => error.message,
          'message',
          contains('.watch can only be used inside the `source` callback'),
        ),
      );
      expect(other.hasSubscribers, isFalse);
    });

    testWidgets('asserts when read inside the builder of a .combine widget', (
      tester,
    ) async {
      final TestSource<int> source = TestSource(0);
      final TestSource<int> other = TestSource(1);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.combine(
            source: (_) => source.watch,
            builder: (_, value, _) => Text('$value ${other.watch}'),
          ),
        ),
      );

      expect(tester.takeException(), isA<AssertionError>());
      expect(source.hasSubscribers, isTrue);
      expect(other.hasSubscribers, isFalse);
    });

    testWidgets(
      'reads and tracks the current state inside a tracked callback',
      (tester) async {
        final TestSource<int> source = TestSource(3);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: WatchBuilder(builder: (_, _) => Text('${source.watch}')),
          ),
        );

        expect(find.text('3'), findsOneWidget);
        expect(source.hasSubscribers, isTrue);
      },
    );
  });
}
