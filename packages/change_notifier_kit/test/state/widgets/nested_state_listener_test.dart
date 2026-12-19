import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/mocks/notifiers.dart';
import '../../shared/mocks/view_state_notifiers.dart';

void main() {
  group('NestedStateListener', () {
    testWidgets('supports multiple nested listeners', (tester) async {
      final provider1 = CounterProvider();
      final provider2 = CounterProvider();

      var listener1Calls = 0;
      var listener2Calls = 0;

      await tester.pumpWidget(
        NestedStateListener(
          listeners: [
            StateListener<int>(
              listenable: provider1,
              listener: (_, _) {
                listener1Calls++;
              },
            ),
            StateListener<int>(
              listenable: provider2,
              listener: (_, _) {
                listener2Calls++;
              },
            ),
          ],
          child: const SizedBox(),
        ),
      );

      provider1.increment();
      await tester.pump();

      expect(listener1Calls, 1);
      expect(listener2Calls, 0);

      provider2.increment();
      await tester.pump();

      expect(listener1Calls, 1);
      expect(listener2Calls, 1);
    });

    testWidgets('nests different listener types', (tester) async {
      final counterProvider = CounterProvider();
      final secondProvider = CounterProvider();

      final viewStateProvider = TestViewStateNotifier<String>(
        const InitialState(),
      );
      final viewStateMultiProvider1 = TestViewStateNotifier<String>(
        const InitialState(),
      );
      final viewStateMultiProvider2 = TestViewStateNotifier<String>(
        const InitialState(),
      );

      var stateListenerCalls = 0;
      var secondListenerCalls = 0;

      var viewStateListenerCalls = 0;
      var viewStateMultiListenerCalls = 0;

      await tester.pumpWidget(
        NestedStateListener(
          listeners: [
            // Explicit StateListener.
            StateListener<int>(
              listenable: counterProvider,
              listener: (_, _) {
                stateListenerCalls++;
              },
            ),

            // StateListener.multi.
            StateListener.multi(
              listenables: () => secondProvider.watch,
              listener: (_, _) {
                secondListenerCalls++;
              },
            ),

            // Explicit ViewStateListener.
            ViewStateListener<String>(
              listenable: viewStateProvider,
              dataStateListener: (_, _) {
                viewStateListenerCalls++;
              },
            ),

            // ViewStateListener.multi.
            ViewStateListener.multi(
              listenables: () => (
                first: viewStateMultiProvider1.watch,
                second: viewStateMultiProvider2.watch,
              ),
              dataStateListener: (_, _) {
                viewStateMultiListenerCalls++;
              },
            ),
          ],
          child: const SizedBox(),
        ),
      );

      // Explicit StateListener.
      counterProvider.increment();
      await tester.pump();

      expect(stateListenerCalls, 1);
      expect(secondListenerCalls, 0);

      // StateListener.multi.
      secondProvider.increment();
      await tester.pump();

      expect(stateListenerCalls, 1);
      expect(secondListenerCalls, 1);

      // Explicit ViewStateListener.
      viewStateProvider.emit(const DataState<String>('explicit'));
      await tester.pump();

      expect(viewStateListenerCalls, 1);

      // ViewStateListener.multi.
      viewStateMultiProvider1.emit(const DataState<String>('first'));
      await tester.pump();

      expect(viewStateMultiListenerCalls, 0);

      viewStateMultiProvider2.emit(const DataState<String>('second'));
      await tester.pump();

      expect(viewStateMultiListenerCalls, 1);
    });

    testWidgets('renders child', (tester) async {
      final provider = CounterProvider();
      const childKey = Key('child');

      await tester.pumpWidget(
        NestedStateListener(
          listeners: [
            StateListener<int>(listenable: provider, listener: (_, _) {}),
          ],
          child: const SizedBox(key: childKey),
        ),
      );

      expect(find.byKey(childKey), findsOneWidget);
    });

    testWidgets('removes nested listeners when removed from the tree', (
      tester,
    ) async {
      final provider1 = CounterProvider();
      final provider2 = CounterProvider();

      var listener1Calls = 0;
      var listener2Calls = 0;

      await tester.pumpWidget(
        NestedStateListener(
          listeners: [
            StateListener<int>(
              listenable: provider1,
              listener: (_, _) {
                listener1Calls++;
              },
            ),
            StateListener<int>(
              listenable: provider2,
              listener: (_, _) {
                listener2Calls++;
              },
            ),
          ],
          child: const SizedBox(),
        ),
      );

      provider1.increment();
      provider2.increment();
      await tester.pump();

      expect(listener1Calls, 1);
      expect(listener2Calls, 1);

      await tester.pumpWidget(const SizedBox());

      provider1.increment();
      provider2.increment();
      await tester.pump();

      expect(listener1Calls, 1);
      expect(listener2Calls, 1);
    });
  });
}
