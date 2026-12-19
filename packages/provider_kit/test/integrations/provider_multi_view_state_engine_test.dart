// ignore_for_file: invalid_use_of_internal_member, invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart' show of;

// Shared test double from the ChangeNotifierKit package in the monorepo.
import '../../../change_notifier_kit/test/shared/mocks/view_state_notifiers.dart';

MultiViewStateEngine<T> _engine<T>({
  required MultiStateListenables<T> listenables,
  MultiViewStateBuilderCallback<T>? builder,
  MultiViewStateListenerCallback<T>? listener,
  ListenWhen<T>? listenWhen,
  RebuildWhen<T>? rebuildWhen,
  bool callListenerOnInit = false,
  Widget? child,
}) {
  return MultiViewStateEngine<T>(
    listenables: listenables,
    builder: builder,
    listener: listener,
    listenWhen: listenWhen,
    rebuildWhen: rebuildWhen,
    callListenerOnInit: callListenerOnInit,
    widgetName: 'MultiViewStateEngine',
    child: child,
  );
}

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

/// Keeps the same engine child while replacing the Provider-owned object.
Widget _switchableStringOwnerProvider({
  required _StringViewStateOwner Function() owner,
  required ValueChanged<StateSetter> onStateSetter,
  required Widget child,
}) {
  return StatefulBuilder(
    builder: (context, setState) {
      onStateSetter(setState);
      return ChangeNotifierProvider<_StringViewStateOwner>.value(
        value: owner(),
        child: child,
      );
    },
  );
}

class _StringViewStateOwner extends StateNotifier<String> {
  _StringViewStateOwner(super.value)
    : notifier = TestViewStateNotifier<String>(DataState<String>(value));

  final TestViewStateNotifier<String> notifier;

  void disposeResources() {
    notifier.dispose();
    dispose();
  }
}

class _IntViewStateOwner extends StateNotifier<int> {
  _IntViewStateOwner(super.value)
    : notifier = TestViewStateNotifier<int>(DataState<int>(value));

  final TestViewStateNotifier<int> notifier;

  void disposeResources() {
    notifier.dispose();
    dispose();
  }
}

class _ProxyViewStateNotifier extends TestViewStateNotifier<String> {
  _ProxyViewStateNotifier() : super(const DataState<String>('initial'));

  int sourceValue = 0;

  void updateSource(int value) {
    sourceValue = value;
  }
}

class _ViewStateSelection {
  const _ViewStateSelection(this.index);

  final int index;
}

void main() {
  group('MultiViewStateEngine ProviderKit integration', () {
    testWidgets('resolves multiple Provider-owned listenables with of', (
      tester,
    ) async {
      final stringOwner = _StringViewStateOwner('first');
      final intOwner = _IntViewStateOwner(10);
      final buildValues = <(String, int)>[];
      final listenerValues = <(String, int)>[];

      await tester.pumpWidget(
        _host(
          ChangeNotifierProvider<_StringViewStateOwner>.value(
            value: stringOwner,
            child: ChangeNotifierProvider<_IntViewStateOwner>.value(
              value: intOwner,
              child:
                  _engine<({ViewState<String> first, ViewState<int> second})>(
                    listenables: () => (
                      first: of<_StringViewStateOwner>().notifier.watch,
                      second: of<_IntViewStateOwner>().notifier.watch,
                    ),
                    builder: (_, state, _, _) {
                      buildValues.add((state.first.data, state.second.data));
                      return const SizedBox();
                    },
                    listener: (_, state, _) {
                      listenerValues.add((state.first.data, state.second.data));
                    },
                  ),
            ),
          ),
        ),
      );

      expect(buildValues, [('first', 10)]);
      expect(listenerValues, isEmpty);

      stringOwner.notifier.emit(const DataState<String>('updated'));
      await tester.pump();

      expect(buildValues, [('first', 10), ('updated', 10)]);
      expect(listenerValues, [('updated', 10)]);

      intOwner.notifier.emit(const DataState<int>(11));
      await tester.pump();

      expect(buildValues, [('first', 10), ('updated', 10), ('updated', 11)]);
      expect(listenerValues, [('updated', 10), ('updated', 11)]);

      await tester.pumpWidget(const SizedBox());
      stringOwner.disposeResources();
      intOwner.disposeResources();
    });

    testWidgets(
      'subscribes to a Provider-owned ViewStateNotifier and rebinds when the Provider instance changes',
      (tester) async {
        final first = TestViewStateNotifier<String>(
          const DataState<String>('first'),
        );

        final second = TestViewStateNotifier<String>(
          const DataState<String>('second'),
        );

        var activeProvider = first;
        late StateSetter replaceProvider;

        final buildStates = <String>[];
        final listenerStates = <String>[];

        var collectionCount = 0;

        // Keep the same engine widget while replacing the Provider value.
        final engine = _engine<ViewState<String>>(
          listenables: () {
            collectionCount++;
            return of<TestViewStateNotifier<String>>().watch;
          },
          builder: (_, state, _, _) {
            buildStates.add(state.data);
            return Text(state.data);
          },
          listener: (_, state, _) {
            listenerStates.add(state.data);
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                replaceProvider = setState;

                return ChangeNotifierProvider<
                  TestViewStateNotifier<String>
                >.value(value: activeProvider, child: engine);
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, ['first']);
        expect(listenerStates, isEmpty);

        // The currently provided notifier must be observed.
        first.emit(const DataState<String>('first updated'));
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates, ['first', 'first updated']);
        expect(listenerStates, ['first updated']);

        // Replace the Provider value with another notifier.
        replaceProvider(() {
          activeProvider = second;
        });
        await tester.pump();

        // Replacement establishes a new baseline, not a listener event.
        expect(collectionCount, 3);
        expect(buildStates, ['first', 'first updated', 'second']);
        expect(listenerStates, ['first updated']);

        // The old notifier must no longer trigger updates.
        first.emit(const DataState<String>('stale update'));
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, ['first', 'first updated', 'second']);
        expect(listenerStates, ['first updated']);

        // The replacement notifier must now be observed.
        second.emit(const DataState<String>('second updated'));
        await tester.pump();

        expect(collectionCount, 4);
        expect(buildStates, [
          'first',
          'first updated',
          'second',
          'second updated',
        ]);
        expect(listenerStates, ['first updated', 'second updated']);

        await tester.pumpWidget(const SizedBox());

        expect(first.hasListeners, isFalse);
        expect(second.hasListeners, isFalse);

        first.dispose();
        second.dispose();
      },
    );

    testWidgets(
      'replacing a Provider-owned notifier with equal state establishes a new baseline',
      (tester) async {
        final first = TestViewStateNotifier<String>(
          const DataState<String>('same'),
        );

        final second = TestViewStateNotifier<String>(
          const DataState<String>('same'),
        );

        var activeProvider = first;
        late StateSetter replaceProvider;

        final buildStates = <String>[];
        final listenerStates = <String>[];

        final engine = _engine<ViewState<String>>(
          listenables: () => of<TestViewStateNotifier<String>>().watch,
          builder: (_, state, _, _) {
            buildStates.add(state.data);
            return Text(state.data);
          },
          listener: (_, state, _) {
            listenerStates.add(state.data);
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                replaceProvider = setState;

                return ChangeNotifierProvider<
                  TestViewStateNotifier<String>
                >.value(value: activeProvider, child: engine);
              },
            ),
          ),
        );

        expect(buildStates, ['same']);
        expect(listenerStates, isEmpty);

        // Replace with a different notifier having the same state.
        replaceProvider(() {
          activeProvider = second;
        });
        await tester.pump();

        expect(buildStates, ['same', 'same']);
        expect(listenerStates, isEmpty);

        // The old notifier is no longer observed.
        first.emit(const DataState<String>('old update'));
        await tester.pump();

        expect(buildStates, ['same', 'same']);
        expect(listenerStates, isEmpty);

        // The new notifier is observed.
        second.emit(const DataState<String>('new update'));
        await tester.pump();

        expect(buildStates, ['same', 'same', 'new update']);
        expect(listenerStates, ['new update']);

        await tester.pumpWidget(const SizedBox());

        expect(first.hasListeners, isFalse);
        expect(second.hasListeners, isFalse);

        first.dispose();
        second.dispose();
      },
    );

    testWidgets(
      'schedules rebuild when a Provider dependency is added without changing combined state',
      (tester) async {
        final trigger = TestViewStateNotifier<bool>(
          const DataState<bool>(false),
        );

        final owner = _StringViewStateOwner('provider');

        final buildValues = <int>[];
        final listenerValues = <int>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_StringViewStateOwner>.value(
              value: owner,
              child: _engine<int>(
                listenables: () {
                  if (trigger.watch.data) {
                    // Dynamically add both the Provider identity dependency
                    // and its nested ViewStateNotifier dependency.
                    final providerState =
                        of<_StringViewStateOwner>().notifier.watch;

                    assert(providerState is DataState<String>);
                  }

                  return 0;
                },
                builder: (_, state, _, _) {
                  buildValues.add(state);
                  return Text('$state');
                },
                listener: (_, state, _) {
                  listenerValues.add(state);
                },
              ),
            ),
          ),
        );

        expect(buildValues, [0]);
        expect(listenerValues, isEmpty);

        // This causes _handleChange to collect dependencies again.
        trigger.emit(const DataState<bool>(true));
        await tester.pump();

        // The dependency addition must schedule a rebuild.
        expect(buildValues, [0, 0]);

        // The combined state hasn't changed, so no listener event is delivered.
        expect(listenerValues, isEmpty);

        expect(owner.notifier.hasListeners, isTrue);

        await tester.pumpWidget(const SizedBox());

        expect(owner.notifier.hasListeners, isFalse);

        trigger.dispose();
        owner.disposeResources();
      },
    );
    testWidgets(
      'works with ListenableProvider.value and rebinds when the Provider instance changes',
      (tester) async {
        final first = TestViewStateNotifier<String>(
          const DataState<String>('first'),
        );

        final second = TestViewStateNotifier<String>(
          const DataState<String>('second'),
        );

        var activeProvider = first;
        late StateSetter replaceProvider;

        final buildStates = <String>[];
        final listenerStates = <String>[];

        var collectionCount = 0;

        final engine = _engine<ViewState<String>>(
          listenables: () {
            collectionCount++;
            return of<TestViewStateNotifier<String>>().watch;
          },
          builder: (_, state, _, _) {
            buildStates.add(state.data);
            return Text(state.data);
          },
          listener: (_, state, _) {
            listenerStates.add(state.data);
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                replaceProvider = setState;

                return ListenableProvider<TestViewStateNotifier<String>>.value(
                  value: activeProvider,
                  child: engine,
                );
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, ['first']);
        expect(listenerStates, isEmpty);

        // The first notifier is observed.
        first.emit(const DataState<String>('first updated'));
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates, ['first', 'first updated']);
        expect(listenerStates, ['first updated']);

        // Replace the provided notifier.
        replaceProvider(() {
          activeProvider = second;
        });
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, ['first', 'first updated', 'second']);
        expect(listenerStates, ['first updated']);

        // The old notifier must no longer trigger updates.
        first.emit(const DataState<String>('stale update'));
        await tester.pump();

        expect(collectionCount, 3);
        expect(listenerStates, ['first updated']);

        // The replacement notifier must now be observed.
        second.emit(const DataState<String>('second updated'));
        await tester.pump();

        expect(collectionCount, 4);
        expect(buildStates, [
          'first',
          'first updated',
          'second',
          'second updated',
        ]);
        expect(listenerStates, ['first updated', 'second updated']);

        await tester.pumpWidget(const SizedBox());

        expect(first.hasListeners, isFalse);
        expect(second.hasListeners, isFalse);

        first.dispose();
        second.dispose();
      },
    );

    testWidgets(
      'works with ChangeNotifierProxyProvider and reuses its notifier',
      (tester) async {
        var sourceValue = 1;

        late StateSetter updateSource;
        late _ProxyViewStateNotifier notifier;

        var createCount = 0;
        var proxyUpdateCount = 0;
        var collectionCount = 0;

        final buildStates = <String>[];
        final listenerStates = <String>[];

        final engine = _engine<ViewState<String>>(
          listenables: () {
            collectionCount++;
            return of<_ProxyViewStateNotifier>().watch;
          },
          builder: (_, state, _, _) {
            buildStates.add(state.data);
            return Text(state.data);
          },
          listener: (_, state, _) {
            listenerStates.add(state.data);
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateSource = setState;

                return Provider<int>.value(
                  value: sourceValue,
                  child:
                      ChangeNotifierProxyProvider<int, _ProxyViewStateNotifier>(
                        create: (_) {
                          createCount++;
                          return notifier = _ProxyViewStateNotifier();
                        },
                        update: (_, value, previous) {
                          proxyUpdateCount++;

                          final current = previous!;
                          current.updateSource(value);

                          return current;
                        },
                        child: engine,
                      ),
                );
              },
            ),
          ),
        );

        expect(createCount, 1);
        expect(proxyUpdateCount, greaterThan(0));
        expect(notifier.sourceValue, 1);

        expect(collectionCount, 1);
        expect(buildStates, ['initial']);
        expect(listenerStates, isEmpty);

        final initialProxyUpdateCount = proxyUpdateCount;

        // Change the upstream Provider value.
        updateSource(() {
          sourceValue = 2;
        });

        await tester.pump();

        // The proxy updates but reuses the same notifier.
        expect(proxyUpdateCount, greaterThan(initialProxyUpdateCount));
        expect(createCount, 1);
        expect(notifier.sourceValue, 2);

        // Reusing the same notifier must not cause dependency recollection.
        expect(collectionCount, 1);
        expect(buildStates, ['initial']);
        expect(listenerStates, isEmpty);

        // The engine must still be subscribed to the reused notifier.
        notifier.emit(const DataState<String>('updated'));

        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates, ['initial', 'updated']);
        expect(listenerStates, ['updated']);

        // ChangeNotifierProxyProvider owns and disposes the notifier.
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'supports ProxyProvider values feeding ListenableProxyProvider notifiers',
      (tester) async {
        final first = TestViewStateNotifier<String>(
          const DataState<String>('first'),
        );

        final second = TestViewStateNotifier<String>(
          const DataState<String>('second'),
        );

        var selection = 0;
        late StateSetter updateSelection;

        final buildStates = <String>[];
        final listenerStates = <String>[];

        var collectionCount = 0;

        final engine = _engine<ViewState<String>>(
          listenables: () {
            collectionCount++;
            return of<TestViewStateNotifier<String>>().watch;
          },
          builder: (_, state, _, _) {
            buildStates.add(state.data);
            return Text(state.data);
          },
          listener: (_, state, _) {
            listenerStates.add(state.data);
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateSelection = setState;

                return Provider<int>.value(
                  value: selection,
                  child: ProxyProvider<int, _ViewStateSelection>(
                    update: (_, index, _) => _ViewStateSelection(index),
                    child:
                        ListenableProxyProvider<
                          _ViewStateSelection,
                          TestViewStateNotifier<String>
                        >(
                          update: (_, selected, _) =>
                              selected.index == 0 ? first : second,
                          // The notifiers are externally owned by this test.
                          dispose: (_, _) {},
                          child: engine,
                        ),
                  ),
                );
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, ['first']);
        expect(listenerStates, isEmpty);

        // The currently selected notifier is observed.
        first.emit(const DataState<String>('first updated'));
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates, ['first', 'first updated']);
        expect(listenerStates, ['first updated']);

        // Change the upstream selection. The proxy chain now exposes second.
        updateSelection(() {
          selection = 1;
        });

        await tester.pump();

        // Replacing the selected notifier establishes a new baseline.
        expect(collectionCount, 3);
        expect(buildStates, ['first', 'first updated', 'second']);
        expect(listenerStates, ['first updated']);

        // The previously selected notifier must no longer be observed.
        first.emit(const DataState<String>('stale update'));
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, ['first', 'first updated', 'second']);
        expect(listenerStates, ['first updated']);

        // The newly selected notifier must be observed.
        second.emit(const DataState<String>('second updated'));
        await tester.pump();

        expect(collectionCount, 4);
        expect(buildStates, [
          'first',
          'first updated',
          'second',
          'second updated',
        ]);
        expect(listenerStates, ['first updated', 'second updated']);

        await tester.pumpWidget(const SizedBox());

        expect(first.hasListeners, isFalse);
        expect(second.hasListeners, isFalse);

        first.dispose();
        second.dispose();
      },
    );

    testWidgets(
      'tracks multiple Provider dependencies independently when one is replaced',
      (tester) async {
        final firstMedia = TestViewStateNotifier<String>(
          const DataState<String>('first media'),
        );

        final secondMedia = TestViewStateNotifier<String>(
          const DataState<String>('second media'),
        );

        final profile = TestViewStateNotifier<int>(const DataState<int>(10));

        var activeMedia = firstMedia;
        late StateSetter replaceMedia;

        final buildValues = <(String, int)>[];
        final listenerValues = <(String, int)>[];

        var collectionCount = 0;

        final engine =
            _engine<({ViewState<String> media, ViewState<int> profile})>(
              listenables: () {
                collectionCount++;

                return (
                  media: of<TestViewStateNotifier<String>>().watch,
                  profile: of<TestViewStateNotifier<int>>().watch,
                );
              },
              builder: (_, state, _, _) {
                buildValues.add((state.media.data, state.profile.data));
                return const SizedBox();
              },
              listener: (_, state, _) {
                listenerValues.add((state.media.data, state.profile.data));
              },
            );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                replaceMedia = setState;

                return ChangeNotifierProvider<
                  TestViewStateNotifier<String>
                >.value(
                  value: activeMedia,
                  child:
                      ChangeNotifierProvider<TestViewStateNotifier<int>>.value(
                        value: profile,
                        child: engine,
                      ),
                );
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildValues, [('first media', 10)]);
        expect(listenerValues, isEmpty);

        // Both Provider dependencies initially work.
        firstMedia.emit(const DataState<String>('first media updated'));
        await tester.pump();

        expect(buildValues.last, ('first media updated', 10));
        expect(listenerValues.last, ('first media updated', 10));

        profile.emit(const DataState<int>(11));
        await tester.pump();

        expect(buildValues.last, ('first media updated', 11));
        expect(listenerValues.last, ('first media updated', 11));

        // Replace only the media Provider. The profile Provider remains unchanged.
        replaceMedia(() {
          activeMedia = secondMedia;
        });

        await tester.pump();

        expect(collectionCount, 4);
        expect(buildValues.last, ('second media', 11));

        // Provider replacement establishes a new baseline, not a listener event.
        expect(listenerValues, [
          ('first media updated', 10),
          ('first media updated', 11),
        ]);

        // The old media notifier must be detached.
        expect(firstMedia.hasListeners, isFalse);

        firstMedia.emit(const DataState<String>('stale media update'));
        await tester.pump();

        expect(collectionCount, 4);
        expect(buildValues.last, ('second media', 11));

        // The unchanged profile Provider must remain subscribed.
        expect(profile.hasListeners, isTrue);

        profile.emit(const DataState<int>(12));
        await tester.pump();

        expect(collectionCount, 5);
        expect(buildValues.last, ('second media', 12));
        expect(listenerValues.last, ('second media', 12));

        // The replacement media Provider must also be subscribed.
        secondMedia.emit(const DataState<String>('second media updated'));
        await tester.pump();

        expect(collectionCount, 6);
        expect(buildValues.last, ('second media updated', 12));
        expect(listenerValues.last, ('second media updated', 12));

        await tester.pumpWidget(const SizedBox());

        expect(firstMedia.hasListeners, isFalse);
        expect(secondMedia.hasListeners, isFalse);
        expect(profile.hasListeners, isFalse);

        firstMedia.dispose();
        secondMedia.dispose();
        profile.dispose();
      },
    );

    testWidgets(
      'rebinds nested notifier subscriptions when the Provider-owned object changes',
      (tester) async {
        final firstOwner = _StringViewStateOwner('same');
        final secondOwner = _StringViewStateOwner('same');
        var activeOwner = firstOwner;
        late StateSetter replaceOwner;
        var collectionCount = 0;
        final buildValues = <String>[];
        final listenerValues = <String>[];

        final engine = _engine<ViewState<String>>(
          listenables: () {
            collectionCount++;
            return of<_StringViewStateOwner>().notifier.watch;
          },
          builder: (_, state, _, _) {
            buildValues.add(state.data);
            return Text(state.data);
          },
          listener: (_, state, _) => listenerValues.add(state.data),
        );

        await tester.pumpWidget(
          _host(
            _switchableStringOwnerProvider(
              owner: () => activeOwner,
              onStateSetter: (setState) => replaceOwner = setState,
              child: engine,
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildValues, ['same']);
        expect(listenerValues, isEmpty);

        // Replacing the Provider value establishes a new baseline.
        // The replacement itself is not a state-listener event.
        replaceOwner(() => activeOwner = secondOwner);
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildValues, ['same', 'same']);
        expect(listenerValues, isEmpty);

        // The removed notifier is no longer observed.
        firstOwner.notifier.emit(const DataState<String>('stale update'));
        await tester.pump();

        expect(collectionCount, 2);
        expect(listenerValues, isEmpty);

        secondOwner.notifier.emit(const DataState<String>('new update'));
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildValues, ['same', 'same', 'new update']);
        expect(listenerValues, ['new update']);

        await tester.pumpWidget(const SizedBox());
        firstOwner.disposeResources();
        secondOwner.disposeResources();
      },
    );

    testWidgets('throws ProviderNotFoundException when a Provider is missing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _engine<ViewState<String>>(
            listenables: () => of<_StringViewStateOwner>().notifier.watch,
            builder: (_, _, _, _) => const SizedBox(),
          ),
        ),
      );

      expect(tester.takeException(), isA<ProviderNotFoundException>());
    });
    testWidgets(
      'stops tracking a Provider dependency after the callback removes it',
      (tester) async {
        final trigger = TestViewStateNotifier<bool>(
          const DataState<bool>(false),
        );
        final firstOwner = _StringViewStateOwner('first');
        final secondOwner = _StringViewStateOwner('second');

        var activeOwner = firstOwner;
        late StateSetter replaceOwner;

        var collectionCount = 0;
        final buildValues = <String>[];
        final listenerValues = <String>[];

        final engine = _engine<({bool enabled, String? value})>(
          listenables: () {
            collectionCount++;
            final enabled = trigger.watch.data;

            if (!enabled) {
              return (enabled: false, value: null);
            }

            return (
              enabled: true,
              value: of<_StringViewStateOwner>().notifier.watch.data,
            );
          },
          builder: (_, state, _, _) {
            final value = state.value ?? 'disabled';
            buildValues.add(value);
            return Text(value);
          },
          listener: (_, state, _) {
            listenerValues.add(state.value ?? 'disabled');
          },
        );

        await tester.pumpWidget(
          _host(
            _switchableStringOwnerProvider(
              owner: () => activeOwner,
              onStateSetter: (setState) => replaceOwner = setState,
              child: engine,
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildValues, ['disabled']);
        expect(listenerValues, isEmpty);

        // Turn the conditional Provider dependency on.
        trigger.emit(const DataState<bool>(true));
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildValues, ['disabled', 'first']);
        expect(firstOwner.notifier.hasListeners, isTrue);

        // Turn it off. The Provider dependency should be removed from tracking.
        trigger.emit(const DataState<bool>(false));
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildValues, ['disabled', 'first', 'disabled']);
        expect(listenerValues, ['first', 'disabled']);
        expect(firstOwner.notifier.hasListeners, isFalse);

        // Replacing the now-unused Provider must not recollect the callback.
        replaceOwner(() {
          activeOwner = secondOwner;
        });
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildValues, ['disabled', 'first', 'disabled']);
        expect(listenerValues, ['first', 'disabled']);
        expect(secondOwner.notifier.hasListeners, isFalse);

        await tester.pumpWidget(const SizedBox());

        trigger.dispose();
        firstOwner.disposeResources();
        secondOwner.disposeResources();
      },
    );
    testWidgets(
      'preserves EmptyState.onRefresh for Provider-owned listenables',
      (tester) async {
        final stringOwner = _StringViewStateOwner('initial');
        final intOwner = _IntViewStateOwner(10);

        var stringRefreshCalls = 0;
        var intRefreshCalls = 0;

        void Function()? stringOnRefresh;
        void Function()? intOnRefresh;

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_StringViewStateOwner>.value(
              value: stringOwner,
              child: ChangeNotifierProvider<_IntViewStateOwner>.value(
                value: intOwner,
                child:
                    _engine<({ViewState<String> first, ViewState<int> second})>(
                      listenables: () => (
                        first: of<_StringViewStateOwner>().notifier.watch,
                        second: of<_IntViewStateOwner>().notifier.watch,
                      ),
                      builder: (_, state, _, _) {
                        final firstState = state.first;
                        final secondState = state.second;

                        if (firstState is EmptyState<String>) {
                          stringOnRefresh = firstState.onRefresh;
                        }

                        if (secondState is EmptyState<int>) {
                          intOnRefresh = secondState.onRefresh;
                        }

                        return const SizedBox();
                      },
                    ),
              ),
            ),
          ),
        );

        stringOwner.notifier.emit(
          EmptyState<String>('No items found', () => stringRefreshCalls++),
        );
        await tester.pump();

        expect(stringOnRefresh, isNotNull);
        expect(intOnRefresh, isNull);

        intOwner.notifier.emit(
          EmptyState<int>('No results found', () => intRefreshCalls++),
        );
        await tester.pump();

        expect(stringOnRefresh, isNotNull);
        expect(intOnRefresh, isNotNull);

        stringOnRefresh!();
        intOnRefresh!();

        expect(stringRefreshCalls, 1);
        expect(intRefreshCalls, 1);

        await tester.pumpWidget(const SizedBox());

        stringOwner.disposeResources();
        intOwner.disposeResources();
      },
    );
  });
}
