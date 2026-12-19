
// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart'
    as core
    show StateField;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

import '../../../../change_notifier_kit/test/shared/mocks/notifiers.dart';
import '../../../../change_notifier_kit/test/shared/mocks/view_state_notifiers.dart';

class _StateFieldOwner extends ChangeNotifier {
  _StateFieldOwner()
    : rating = core.StateField<int>(0),
      featuredRating = core.StateField<int>(50);

  final core.StateField<int> rating;
  final core.StateField<int> featuredRating;

  @override
  void dispose() {
    rating.dispose();
    featuredRating.dispose();
    super.dispose();
  }
}

class _NestedViewStateOwner extends ChangeNotifier {
  _NestedViewStateOwner()
    : notifier = TestViewStateNotifier<int>(
        const DataState<int>(10),
      );

  final TestViewStateNotifier<int> notifier;

  @override
  void dispose() {
    notifier.dispose();
    super.dispose();
  }
}

void main() {
  group('NestedStateListener', () {
    testWidgets(
      'nests all StateListener and ViewStateListener variants',
      (tester) async {
        // Direct StateListener.
        final directCounter = CounterProvider();

        // Provider-backed StateListener.of.
        final providerCounter = CounterProvider(5);

        // Provider-backed StateField for StateListener.of.
        final stateFieldOwner = _StateFieldOwner();

        // Direct StateListener.multi dependencies.
        final directMultiCounter = CounterProvider(20);
        final directMultiRating = core.StateField<int>(30);

        // Direct ViewStateListener.
        final directViewState = TestViewStateNotifier<String>(
          const InitialState<String>(),
        );

        // Provider-backed ViewStateListener.of and multi.
        final providerViewState = TestViewStateNotifier<String>(
          const DataState<String>('provider-initial'),
        );

        // Nested ViewStateListenable for Provider-backed multi.
        final nestedViewStateOwner = _NestedViewStateOwner();

        // Direct ViewStateListener.multi dependencies.
        final directMultiViewState = TestViewStateNotifier<String>(
          const DataState<String>('direct-initial'),
        );

        final directMultiNestedViewState = TestViewStateNotifier<int>(
          const DataState<int>(100),
        );

        addTearDown(directCounter.dispose);
        addTearDown(providerCounter.dispose);
        addTearDown(stateFieldOwner.dispose);
        addTearDown(directMultiCounter.dispose);
        addTearDown(directMultiRating.dispose);
        addTearDown(directViewState.dispose);
        addTearDown(providerViewState.dispose);
        addTearDown(nestedViewStateOwner.dispose);
        addTearDown(directMultiViewState.dispose);
        addTearDown(directMultiNestedViewState.dispose);

        final directStateCalls = <int>[];
        final stateOfCalls = <int>[];
        final stateSelectCalls = <int>[];

        final providerMultiStateCalls = <(int, int)>[];
        final directMultiStateCalls = <(int, int)>[];

        final directViewStateCalls = <String>[];
        final viewStateOfCalls = <String>[];

        final providerMultiViewStateCalls = <(String, int)>[];
        final directMultiViewStateCalls = <(String, int)>[];

        const childKey = Key('nested-listener-child');

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<CounterProvider>.value(
                value: providerCounter,
              ),
              ChangeNotifierProvider<core.StateField<int>>.value(
                value: stateFieldOwner.featuredRating,
              ),
              ChangeNotifierProvider<_StateFieldOwner>.value(
                value: stateFieldOwner,
              ),
              ChangeNotifierProvider<TestViewStateNotifier<String>>.value(
                value: providerViewState,
              ),
              ChangeNotifierProvider<_NestedViewStateOwner>.value(
                value: nestedViewStateOwner,
              ),
            ],
            child: NestedStateListener(
              listeners: [
                // 1. Direct StateListener.
                StateListener<int>(
                  listenable: directCounter,
                  listener: (_, state) {
                    directStateCalls.add(state);
                  },
                ),

                // 2. StateListener.of.
                // The provided StateField is itself the listenable.
                StateListener.of<core.StateField<int>, int>(
                  listener: (_, state) {
                    stateOfCalls.add(state);
                  },
                ),

                // 3. StateListener.select.
                // Selects a nested StateField from a Provider-owned object.
                StateListener.select<_StateFieldOwner, int>(
                  selector: (owner) => owner.rating,
                  listener: (_, state) {
                    stateSelectCalls.add(state);
                  },
                ),

                // 4. StateListener.multi using Provider resolution.
                // Uses of() to resolve Provider dependencies and access
                // a nested StateField.
                StateListener.multi(
                  listenables: () {
                    final owner = of<_StateFieldOwner>();

                    return (
                      counter: of<CounterProvider>().watch,
                      rating: owner.rating.watch,
                    );
                  },
                  listener: (_, state) {
                    providerMultiStateCalls.add((
                      state.counter,
                      state.rating,
                    ));
                  },
                ),

                // 5. StateListener.multi using direct listenables.
                // No Provider lookup is required.
                StateListener.multi(
                  listenables: () => (
                    counter: directMultiCounter.watch,
                    rating: directMultiRating.watch,
                  ),
                  listener: (_, state) {
                    directMultiStateCalls.add((
                      state.counter,
                      state.rating,
                    ));
                  },
                ),

                // 6. Direct ViewStateListener.
                ViewStateListener<String>(
                  listenable: directViewState,
                  dataStateListener: (_, state) {
                    directViewStateCalls.add(state);
                  },
                ),

                // 7. ViewStateListener.of.
                ViewStateListener.of<
                  TestViewStateNotifier<String>,
                  String
                >(
                  dataStateListener: (_, state) {
                    viewStateOfCalls.add(state);
                  },
                ),

                // 8. ViewStateListener.multi using Provider resolution.
                // Uses of() to resolve a Provider-owned ViewStateListenable
                // and access a nested ViewStateListenable.
                ViewStateListener.multi(
                  listenables: () {
                    final owner = of<_NestedViewStateOwner>();

                    return (
                      first: of<TestViewStateNotifier<String>>().watch,
                      nested: owner.notifier.watch,
                    );
                  },
                  dataStateListener: (_, state) {
                    providerMultiViewStateCalls.add((
                      state.first.data,
                      state.nested.data,
                    ));
                  },
                ),

                // 9. ViewStateListener.multi using direct listenables.
                // No Provider lookup is required.
                ViewStateListener.multi(
                  listenables: () => (
                    first: directMultiViewState.watch,
                    nested: directMultiNestedViewState.watch,
                  ),
                  dataStateListener: (_, state) {
                    directMultiViewStateCalls.add((
                      state.first.data,
                      state.nested.data,
                    ));
                  },
                ),
              ],
              child: const SizedBox(key: childKey),
            ),
          ),
        );

        expect(find.byKey(childKey), findsOneWidget);

        // No listener should be called during initialization.
        expect(directStateCalls, isEmpty);
        expect(stateOfCalls, isEmpty);
        expect(stateSelectCalls, isEmpty);
        expect(providerMultiStateCalls, isEmpty);
        expect(directMultiStateCalls, isEmpty);

        expect(directViewStateCalls, isEmpty);
        expect(viewStateOfCalls, isEmpty);
        expect(providerMultiViewStateCalls, isEmpty);
        expect(directMultiViewStateCalls, isEmpty);

        // 1. Direct StateListener.
        directCounter.increment();
        await tester.pump();

        expect(directStateCalls, [directCounter.state]);
        expect(stateOfCalls, isEmpty);

        // 2. StateListener.of.
        stateFieldOwner.featuredRating.state = 51;
        await tester.pump();

        expect(stateOfCalls, [51]);
        expect(directStateCalls, hasLength(1));

        // 3. StateListener.select.
        stateFieldOwner.rating.state = 1;
        await tester.pump();

        expect(stateSelectCalls, [1]);

        // 4. StateListener.multi using Provider resolution.
        // The nested rating update also notifies this multi listener.
        expect(providerMultiStateCalls, [(5, 1)]);

        providerCounter.increment();
        await tester.pump();

        expect(providerMultiStateCalls, [
          (5, 1),
          (6, 1),
        ]);

        // 5. StateListener.multi using direct listenables.
        directMultiCounter.increment();
        await tester.pump();

        expect(directMultiStateCalls, [(21, 30)]);

        directMultiRating.state = 31;
        await tester.pump();

        expect(directMultiStateCalls, [
          (21, 30),
          (21, 31),
        ]);

        // 6. Direct ViewStateListener.
        directViewState.emit(
          const DataState<String>('direct'),
        );
        await tester.pump();

        expect(directViewStateCalls, ['direct']);
        expect(viewStateOfCalls, isEmpty);

        // 7. ViewStateListener.of.
        providerViewState.emit(
          const DataState<String>('provider-updated'),
        );
        await tester.pump();

        expect(viewStateOfCalls, ['provider-updated']);

        // 8. ViewStateListener.multi using Provider resolution.
        // Both dependencies are in DataState.
        expect(providerMultiViewStateCalls, [
          ('provider-updated', 10),
        ]);

        nestedViewStateOwner.notifier.emit(
          const DataState<int>(11),
        );
        await tester.pump();

        expect(providerMultiViewStateCalls, [
          ('provider-updated', 10),
          ('provider-updated', 11),
        ]);

        // 9. ViewStateListener.multi using direct listenables.
        // Both dependencies are already in DataState.
        directMultiViewState.emit(
          const DataState<String>('direct-updated'),
        );
        await tester.pump();

        expect(directMultiViewStateCalls, [
          ('direct-updated', 100),
        ]);

        directMultiNestedViewState.emit(
          const DataState<int>(101),
        );
        await tester.pump();

        expect(directMultiViewStateCalls, [
          ('direct-updated', 100),
          ('direct-updated', 101),
        ]);

        // All listener variants coexist and receive their notifications.
        expect(directStateCalls, hasLength(1));
        expect(stateOfCalls, hasLength(1));
        expect(stateSelectCalls, hasLength(1));
        expect(providerMultiStateCalls, hasLength(2));
        expect(directMultiStateCalls, hasLength(2));

        expect(directViewStateCalls, hasLength(1));
        expect(viewStateOfCalls, hasLength(1));
        expect(providerMultiViewStateCalls, hasLength(2));
        expect(directMultiViewStateCalls, hasLength(2));

        // Remove NestedStateListener and verify subscriptions are detached.
        await tester.pumpWidget(const SizedBox());

        expect(directCounter.hasListeners, isFalse);
        expect(providerCounter.hasListeners, isFalse);

        expect(stateFieldOwner.hasListeners, isFalse);
        expect(stateFieldOwner.rating.hasListeners, isFalse);
        expect(stateFieldOwner.featuredRating.hasListeners, isFalse);

        expect(directMultiCounter.hasListeners, isFalse);
        expect(directMultiRating.hasListeners, isFalse);

        expect(directViewState.hasListeners, isFalse);
        expect(providerViewState.hasListeners, isFalse);

        expect(nestedViewStateOwner.hasListeners, isFalse);
        expect(nestedViewStateOwner.notifier.hasListeners, isFalse);

        expect(directMultiViewState.hasListeners, isFalse);
        expect(directMultiNestedViewState.hasListeners, isFalse);
      },
    );
  });
}
