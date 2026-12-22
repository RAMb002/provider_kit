import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

void main() {
  group('NestedStateListener', () {
    testWidgets('supports multiple nested listeners', (tester) async {
      final CounterSource counter1 = CounterSource();
      final CounterSource counter2 = CounterSource();

      int listener1Calls = 0;
      int listener2Calls = 0;

      await tester.pumpWidget(
        NestedStateListener(
          listeners: [
            StateListener<int>(
              source: (_) => counter1,
              listener: (_, _) {
                listener1Calls++;
              },
            ),
            StateListener<int>(
              source: (_) => counter2,
              listener: (_, _) {
                listener2Calls++;
              },
            ),
          ],
          child: const SizedBox(),
        ),
      );

      counter1.increment();
      await tester.pump();

      expect(listener1Calls, 1);
      expect(listener2Calls, 0);

      counter2.increment();
      await tester.pump();

      expect(listener1Calls, 1);
      expect(listener2Calls, 1);
    });

    testWidgets('nests different listener types', (tester) async {
      final CounterSource counter = CounterSource();
      final CounterSource secondCounter = CounterSource();

      final TestAsyncSource<String> asyncSource = TestAsyncSource();
      final TestAsyncSource<String> asyncCombinedSource1 = TestAsyncSource();
      final TestAsyncSource<String> asyncCombinedSource2 = TestAsyncSource();

      int stateListenerCalls = 0;
      int secondListenerCalls = 0;

      int asyncListenerCalls = 0;
      int asyncCombinedListenerCalls = 0;

      await tester.pumpWidget(
        NestedStateListener(
          listeners: [
            // StateListener.
            StateListener<int>(
              source: (_) => counter,
              listener: (_, _) {
                stateListenerCalls++;
              },
            ),

            // StateListener.combine.
            StateListener.combine(
              source: (_) => secondCounter.watch,
              listener: (_, _) {
                secondListenerCalls++;
              },
            ),

            // AsyncStateListener.
            AsyncStateListener<String>(
              source: (_) => asyncSource,
              onData: (_, _) {
                asyncListenerCalls++;
              },
            ),

            // AsyncStateListener.combine.
            AsyncStateListener.combine(
              source: (_) => (
                first: asyncCombinedSource1.watch,
                second: asyncCombinedSource2.watch,
              ),
              onData: (_, _) {
                asyncCombinedListenerCalls++;
              },
            ),
          ],
          child: const SizedBox(),
        ),
      );

      // StateListener.
      counter.increment();
      await tester.pump();

      expect(stateListenerCalls, 1);
      expect(secondListenerCalls, 0);

      // StateListener.combine.
      secondCounter.increment();
      await tester.pump();

      expect(stateListenerCalls, 1);
      expect(secondListenerCalls, 1);

      // AsyncStateListener.
      asyncSource.emit(const AsyncData('explicit'));
      await tester.pump();

      expect(asyncListenerCalls, 1);

      // AsyncStateListener.combine.
      asyncCombinedSource1.emit(const AsyncData('first'));
      await tester.pump();

      expect(asyncCombinedListenerCalls, 0);

      asyncCombinedSource2.emit(const AsyncData('second'));
      await tester.pump();

      expect(asyncCombinedListenerCalls, 1);
    });

    testWidgets('renders child', (tester) async {
      final CounterSource counter = CounterSource();
      const Key childKey = Key('child');

      await tester.pumpWidget(
        NestedStateListener(
          listeners: [
            StateListener<int>(source: (_) => counter, listener: (_, _) {}),
          ],
          child: const SizedBox(key: childKey),
        ),
      );

      expect(find.byKey(childKey), findsOneWidget);
    });

    testWidgets('removes nested listeners when removed from the tree', (
      tester,
    ) async {
      final CounterSource counter1 = CounterSource();
      final CounterSource counter2 = CounterSource();

      int listener1Calls = 0;
      int listener2Calls = 0;

      await tester.pumpWidget(
        NestedStateListener(
          listeners: [
            StateListener<int>(
              source: (_) => counter1,
              listener: (_, _) {
                listener1Calls++;
              },
            ),
            StateListener<int>(
              source: (_) => counter2,
              listener: (_, _) {
                listener2Calls++;
              },
            ),
          ],
          child: const SizedBox(),
        ),
      );

      counter1.increment();
      counter2.increment();
      await tester.pump();

      expect(listener1Calls, 1);
      expect(listener2Calls, 1);

      await tester.pumpWidget(const SizedBox());

      counter1.increment();
      counter2.increment();
      await tester.pump();

      expect(listener1Calls, 1);
      expect(listener2Calls, 1);
    });
  });
}
