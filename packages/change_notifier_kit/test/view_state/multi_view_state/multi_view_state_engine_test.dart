// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit/change_notifier_kit_base.dart';
import 'package:change_notifier_kit/src/internals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/mocks/view_state_notifiers.dart';

class _ResolvedViewStateOwner {
  const _ResolvedViewStateOwner(this.key, this.notifier);

  final Object key;
  final TestViewStateNotifier<String> notifier;
}

class _ResolvedViewStateOwnerScope extends InheritedWidget {
  const _ResolvedViewStateOwnerScope({
    required this.owner,
    required super.child,
  });

  final _ResolvedViewStateOwner owner;

  @override
  bool updateShouldNotify(_ResolvedViewStateOwnerScope oldWidget) {
    return !identical(owner, oldWidget.owner);
  }
}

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

/// Emits state changes while its parent is being mounted.
class _EmitOnMount extends StatefulWidget {
  const _EmitOnMount({required this.onMount, required this.child});

  final VoidCallback onMount;
  final Widget child;

  @override
  State<_EmitOnMount> createState() => _EmitOnMountState();
}

class _EmitOnMountState extends State<_EmitOnMount> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  group('MultiViewStateEngine', () {
    group('state collection and subscriptions', () {
      testWidgets('collects the initial combined state once', (tester) async {
        final provider = TestViewStateNotifier<String>(
          const DataState<String>('initial'),
        );
        final buildStates = <String>[];
        final aggregateStatuses = <MultiViewStateAggregateStatus>[];
        var collectionCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () {
                collectionCount++;
                return provider.watch;
              },
              builder: (_, state, aggregate, _) {
                buildStates.add(state.data);
                aggregateStatuses.add(aggregate.status);
                return Text(state.data);
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, ['initial']);
        expect(aggregateStatuses, [MultiViewStateAggregateStatus.data]);
        expect(find.text('initial'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        provider.dispose();
      });

      testWidgets('updates aggregate when dependency access order changes', (
        tester,
      ) async {
        final first = TestViewStateNotifier<String>(
          const LoadingState<String>('First'),
        );
        final second = TestViewStateNotifier<String>(
          const LoadingState<String>('Second'),
        );

        var reverseOrder = false;
        final loadingMessages = <String?>[];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              listenables: () {
                if (reverseOrder) {
                  second.watch;
                  first.watch;
                } else {
                  first.watch;
                  second.watch;
                }

                // Keep the combined state unchanged. This test verifies only
                // that aggregation follows the latest dependency order.
                return 0;
              },
              listener: (_, _, aggregate) {
                loadingMessages.add(aggregate.loadingMessage);
              },
              child: const SizedBox(),
            ),
          ),
        );

        expect(loadingMessages, isEmpty);

        // Change the callback's access order without changing its dependencies.
        reverseOrder = true;

        // This notification causes the callback to be collected again.
        second.emit(const LoadingState<String>('Updated Second'));

        await tester.pump();

        expect(loadingMessages, ['Updated Second']);

        await tester.pumpWidget(const SizedBox());
        first.dispose();
        second.dispose();
      });

      testWidgets('collects each notification and batches builder rebuilds', (
        tester,
      ) async {
        final first = TestViewStateNotifier<String>(
          const DataState<String>('first'),
        );
        final second = TestViewStateNotifier<String>(
          const DataState<String>('second'),
        );

        final buildValues = <List<String>>[];
        final listenerValues = <List<String>>[];
        var collectionCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<List<ViewState<String>>>(
              listenables: () {
                collectionCount++;
                return [first.watch, second.watch];
              },
              builder: (_, state, _, _) {
                buildValues.add([for (final item in state) item.data]);
                return const SizedBox();
              },
              listener: (_, state, _) {
                listenerValues.add([for (final item in state) item.data]);
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildValues, [
          ['first', 'second'],
        ]);
        expect(listenerValues, isEmpty);

        first.emit(const DataState<String>('first-updated'));
        second.emit(const DataState<String>('second-updated'));

        // Each notification is collected and delivered separately.
        expect(collectionCount, 3);
        expect(listenerValues, [
          ['first-updated', 'second'],
          ['first-updated', 'second-updated'],
        ]);

        await tester.pump();

        // Rebuild requests in the same frame are coalesced.
        expect(buildValues, [
          ['first', 'second'],
          ['first-updated', 'second-updated'],
        ]);

        await tester.pumpWidget(const SizedBox());
        first.dispose();
        second.dispose();
      });

      testWidgets('does not subscribe to the same notifier more than once', (
        tester,
      ) async {
        final provider = TestViewStateNotifier<String>(
          const DataState<String>('initial'),
        );
        var collectionCount = 0;
        var buildCount = 0;
        var listenerCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<({ViewState<String> first, ViewState<String> second})>(
              listenables: () {
                collectionCount++;
                return (first: provider.watch, second: provider.watch);
              },
              builder: (_, _, _, _) {
                buildCount++;
                return const SizedBox();
              },
              listener: (_, _, _) => listenerCount++,
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildCount, 1);
        expect(listenerCount, 0);

        provider.emit(const DataState<String>('updated'));
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildCount, 2);
        expect(listenerCount, 1);

        await tester.pumpWidget(const SizedBox());
        provider.dispose();
      });

      testWidgets(
        'replaces dependencies when the dependency graph changes during a notification',
        (tester) async {
          final selector = TestViewStateNotifier<bool>(
            const DataState<bool>(false),
          );
          final first = TestViewStateNotifier<String>(
            const DataState<String>('first'),
          );
          final second = TestViewStateNotifier<String>(
            const DataState<String>('second'),
          );

          final buildValues = <String>[];
          final listenerValues = <String>[];
          var collectionCount = 0;

          await tester.pumpWidget(
            _host(
              _engine<ViewState<String>>(
                listenables: () {
                  collectionCount++;
                  final useSecond = selector.watch.data;
                  return useSecond ? second.watch : first.watch;
                },
                builder: (_, state, _, _) {
                  buildValues.add(state.data);
                  return Text(state.data);
                },
                listener: (_, state, _) => listenerValues.add(state.data),
              ),
            ),
          );

          expect(collectionCount, 1);
          expect(buildValues, ['first']);

          // Changing the selector causes the callback to watch second instead.
          selector.emit(const DataState<bool>(true));
          await tester.pump();

          expect(collectionCount, 2);
          expect(buildValues, ['first', 'second']);
          expect(listenerValues, ['second']);

          // The old dependency is no longer observed.
          first.emit(const DataState<String>('stale update'));
          await tester.pump();

          expect(collectionCount, 2);
          expect(listenerValues, ['second']);

          // The newly selected dependency remains observed.
          second.emit(const DataState<String>('second updated'));
          await tester.pump();

          expect(collectionCount, 3);
          expect(buildValues, ['first', 'second', 'second updated']);
          expect(listenerValues, ['second', 'second updated']);

          await tester.pumpWidget(const SizedBox());
          selector.dispose();
          first.dispose();
          second.dispose();
        },
      );

      testWidgets(
        'recollects dependencies when the widget configuration changes without notifying',
        (tester) async {
          final first = TestViewStateNotifier<String>(
            const DataState<String>('first'),
          );
          final second = TestViewStateNotifier<String>(
            const DataState<String>('second'),
          );
          var active = first;
          late StateSetter updateParent;

          final buildValues = <String>[];
          final listenerValues = <String>[];
          var collectionCount = 0;

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  updateParent = setState;
                  return _engine<ViewState<String>>(
                    listenables: () {
                      collectionCount++;
                      return active.watch;
                    },
                    builder: (_, state, _, _) {
                      buildValues.add(state.data);
                      return Text(state.data);
                    },
                    listener: (_, state, _) => listenerValues.add(state.data),
                  );
                },
              ),
            ),
          );

          expect(collectionCount, 1);
          expect(buildValues, ['first']);

          updateParent(() => active = second);
          await tester.pump();

          // Widget configuration changes establish a new baseline, not an event.
          expect(collectionCount, 2);
          expect(buildValues, ['first', 'second']);
          expect(listenerValues, isEmpty);

          first.emit(const DataState<String>('stale update'));
          await tester.pump();

          expect(collectionCount, 2);
          expect(listenerValues, isEmpty);

          second.emit(const DataState<String>('second updated'));
          await tester.pump();

          expect(collectionCount, 3);
          expect(buildValues, ['first', 'second', 'second updated']);
          expect(listenerValues, ['second updated']);

          await tester.pumpWidget(const SizedBox());
          first.dispose();
          second.dispose();
        },
      );

      testWidgets('does not duplicate subscriptions when the parent rebuilds', (
        tester,
      ) async {
        final provider = TestViewStateNotifier<String>(
          const DataState<String>('initial'),
        );
        late StateSetter rebuildParent;
        final buildValues = <String>[];
        final listenerValues = <String>[];
        var collectionCount = 0;

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                rebuildParent = setState;
                return _engine<ViewState<String>>(
                  listenables: () {
                    collectionCount++;
                    return provider.watch;
                  },
                  builder: (_, state, _, _) {
                    buildValues.add(state.data);
                    return Text(state.data);
                  },
                  listener: (_, state, _) => listenerValues.add(state.data),
                );
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildValues, ['initial']);

        rebuildParent(() {});
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildValues, ['initial', 'initial']);
        expect(listenerValues, isEmpty);

        provider.emit(const DataState<String>('updated'));
        await tester.pump();

        // One notifier event must produce one collection and one callback.
        expect(collectionCount, 3);
        expect(buildValues, ['initial', 'initial', 'updated']);
        expect(listenerValues, ['updated']);

        await tester.pumpWidget(const SizedBox());
        provider.dispose();
      });
    });

    group('listener delivery and rebuild scheduling', () {
      testWidgets('does not call the listener on initialization by default', (
        tester,
      ) async {
        final provider = TestViewStateNotifier<String>(
          const DataState<String>('initial'),
        );
        final listenerValues = <String>[];

        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () => provider.watch,
              listener: (_, state, _) => listenerValues.add(state.data),
              child: const SizedBox(),
            ),
          ),
        );

        await tester.pump();
        expect(listenerValues, isEmpty);

        provider.emit(const DataState<String>('updated'));
        await tester.pump();

        expect(listenerValues, ['updated']);

        await tester.pumpWidget(const SizedBox());
        provider.dispose();
      });

      testWidgets('calls the initial listener with the initial aggregate', (
        tester,
      ) async {
        final provider = TestViewStateNotifier<String>(
          const LoadingState<String>('Initial loading', 0.25),
        );
        final listenerSnapshots = <(String?, double?)>[];

        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () => provider.watch,
              callListenerOnInit: true,
              listener: (_, _, aggregate) {
                listenerSnapshots.add((
                  aggregate.loadingMessage,
                  aggregate.loadingProgress,
                ));
              },
              child: const SizedBox(),
            ),
          ),
        );

        await tester.pump();

        expect(listenerSnapshots, [('Initial loading', 0.25)]);

        provider.emit(const LoadingState<String>('Updated loading', 0.5));
        await tester.pump();

        expect(listenerSnapshots, [
          ('Initial loading', 0.25),
          ('Updated loading', 0.5),
        ]);

        await tester.pumpWidget(const SizedBox());
        provider.dispose();
      });

      testWidgets('queues state changes triggered by the initial listener', (
        tester,
      ) async {
        final provider = TestViewStateNotifier<String>(
          const DataState<String>('initial'),
        );

        final listenerValues = <String>[];

        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () => provider.watch,
              callListenerOnInit: true,
              listener: (_, state, _) {
                listenerValues.add(state.data);

                if (state.data == 'initial') {
                  provider.emit(const DataState<String>('updated'));
                }
              },
              child: const SizedBox(),
            ),
          ),
        );

        await tester.pump();

        // The initial listener runs first. Its state change must be queued
        // and delivered afterward, rather than being lost or executed recursively.
        expect(listenerValues, ['initial', 'updated']);

        await tester.pumpWidget(const SizedBox());
        provider.dispose();
      });

      testWidgets(
        'delivers the initial listener before notifications queued during the first build',
        (tester) async {
          final provider = TestViewStateNotifier<String>(
            const DataState<String>('initial'),
          );
          final listenerSnapshots =
              <(MultiViewStateAggregateStatus, String?)>[];
          final buildStatuses = <MultiViewStateAggregateStatus>[];

          await tester.pumpWidget(
            _host(
              _engine<ViewState<String>>(
                listenables: () => provider.watch,
                callListenerOnInit: true,
                builder: (_, _, aggregate, child) {
                  buildStatuses.add(aggregate.status);
                  return child!;
                },
                listener: (_, _, aggregate) {
                  listenerSnapshots.add((
                    aggregate.status,
                    aggregate.loadingMessage,
                  ));
                },
                child: _EmitOnMount(
                  onMount: () {
                    provider.emit(const LoadingState<String>('First update'));
                    provider.emit(const LoadingState<String>('Second update'));
                  },
                  child: const SizedBox(),
                ),
              ),
            ),
          );

          // Changes during the initial build are deferred into one rebuild.
          expect(buildStatuses, [MultiViewStateAggregateStatus.data]);

          await tester.pump();

          expect(buildStatuses, [
            MultiViewStateAggregateStatus.data,
            MultiViewStateAggregateStatus.loading,
          ]);
          expect(listenerSnapshots, [
            (MultiViewStateAggregateStatus.data, null),
            (MultiViewStateAggregateStatus.loading, 'First update'),
            (MultiViewStateAggregateStatus.loading, 'Second update'),
          ]);

          await tester.pumpWidget(const SizedBox());
          provider.dispose();
        },
      );

      testWidgets('queues state changes triggered by a listener', (
        tester,
      ) async {
        final provider = TestViewStateNotifier<String>(
          const DataState<String>('initial'),
        );
        final listenerValues = <String>[];
        final buildValues = <String>[];

        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () => provider.watch,
              builder: (_, state, _, _) {
                buildValues.add(state.data);
                return Text(state.data);
              },
              listener: (_, state, _) {
                listenerValues.add(state.data);
                if (state.data == 'first update') {
                  provider.emit(const DataState<String>('second update'));
                }
              },
            ),
          ),
        );

        provider.emit(const DataState<String>('first update'));
        await tester.pump();

        expect(listenerValues, ['first update', 'second update']);
        expect(buildValues.last, 'second update');
        expect(find.text('second update'), findsOneWidget);

        provider.emit(const DataState<String>('third update'));
        await tester.pump();

        expect(listenerValues, [
          'first update',
          'second update',
          'third update',
        ]);
        expect(buildValues.last, 'third update');

        await tester.pumpWidget(const SizedBox());
        provider.dispose();
      });

      testWidgets('listener-only mode preserves its child', (tester) async {
        final provider = TestViewStateNotifier<String>(
          const DataState<String>('initial'),
        );
        final listenerValues = <String>[];

        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () => provider.watch,
              listener: (_, state, _) => listenerValues.add(state.data),
              child: const Text('Listener child'),
            ),
          ),
        );

        provider.emit(const DataState<String>('updated'));
        await tester.pump();

        expect(find.text('Listener child'), findsOneWidget);
        expect(listenerValues, ['updated']);

        await tester.pumpWidget(const SizedBox());
        provider.dispose();
      });
    });

    group('lifecycle and validation', () {
      testWidgets('removes state subscriptions when the engine is disposed', (
        tester,
      ) async {
        final provider = TestViewStateNotifier<String>(
          const DataState<String>('initial'),
        );

        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () => provider.watch,
              builder: (_, _, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(provider.hasListeners, isTrue);

        await tester.pumpWidget(const SizedBox());

        expect(provider.hasListeners, isFalse);
        provider.dispose();
      });

      testWidgets('asserts when no watched state source is collected', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () => const DataState<String>('data'),
              builder: (_, _, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(tester.takeException(), isA<AssertionError>());
      });

      testWidgets(
        'rejects a watched dependency that is not a ViewStateListenable',
        (tester) async {
          final field = StateField<String>('data');

          await tester.pumpWidget(
            _host(
              _engine<String>(
                listenables: () => field.watch,
                builder: (_, _, _, _) => const SizedBox(),
              ),
            ),
          );

          expect(
            tester.takeException(),
            isA<StateError>().having(
              (error) => error.message,
              'message',
              contains('ViewStateListenable'),
            ),
          );

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );

      testWidgets('cleans the collection scope when listenables throws', (
        tester,
      ) async {
        final field = StateField<String>('data');

        await tester.pumpWidget(
          _host(
            _engine<ViewState<String>>(
              listenables: () {
                field.watch;
                throw StateError('Collection failed');
              },
              builder: (_, _, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(
          tester.takeException(),
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Collection failed',
          ),
        );
        expect(field.hasListeners, isFalse);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });
    });
    group("External package integration", () {
      testWidgets(
        'recollects view-state dependencies when an inherited resolved dependency changes',
        (tester) async {
          final firstNotifier = TestViewStateNotifier<String>(
            const DataState<String>('first'),
          );

          final secondNotifier = TestViewStateNotifier<String>(
            const DataState<String>('second'),
          );

          final thirdNotifier = TestViewStateNotifier<String>(
            const DataState<String>('third'),
          );

          final firstOwner = _ResolvedViewStateOwner('owner', firstNotifier);

          final secondOwner = _ResolvedViewStateOwner('owner', secondNotifier);

          final thirdOwner = _ResolvedViewStateOwner(
            'replacement-owner',
            thirdNotifier,
          );

          var activeOwner = firstOwner;
          late StateSetter updateOwner;

          final buildValues = <String>[];

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (context, setState) {
                  updateOwner = setState;

                  return _ResolvedViewStateOwnerScope(
                    owner: activeOwner,
                    child: _engine<ViewState<String>>(
                      listenables: () {
                        final owner =
                            resolveMultiStateDependency<
                              _ResolvedViewStateOwner
                            >(
                              key: activeOwner.key,
                              resolve: (context) {
                                return context
                                    .getInheritedWidgetOfExactType<
                                      _ResolvedViewStateOwnerScope
                                    >()!
                                    .owner;
                              },
                              registerDependency: (context, value) {
                                context
                                    .dependOnInheritedWidgetOfExactType<
                                      _ResolvedViewStateOwnerScope
                                    >();
                              },
                            );

                        return owner.notifier.watch;
                      },
                      builder: (_, state, aggregate, _) {
                        buildValues.add(state.data);
                        return Text(state.data);
                      },
                    ),
                  );
                },
              ),
            ),
          );

          expect(find.text('first'), findsOneWidget);
          expect(firstNotifier.hasListeners, isTrue);

          // Same key, different resolved object.
          updateOwner(() {
            activeOwner = secondOwner;
          });
          await tester.pump();

          expect(find.text('second'), findsOneWidget);
          expect(firstNotifier.hasListeners, isFalse);
          expect(secondNotifier.hasListeners, isTrue);

          // Different key, same dependency count.
          updateOwner(() {
            activeOwner = thirdOwner;
          });
          await tester.pump();

          expect(find.text('third'), findsOneWidget);
          expect(secondNotifier.hasListeners, isFalse);
          expect(thirdNotifier.hasListeners, isTrue);

          expect(buildValues, ['first', 'second', 'third']);

          await tester.pumpWidget(const SizedBox());

          expect(thirdNotifier.hasListeners, isFalse);

          firstNotifier.dispose();
          secondNotifier.dispose();
          thirdNotifier.dispose();
        },
      );
      testWidgets(
        'schedules a rebuild when resolved dependency identity changes without a meaningful state change',
        (tester) async {
          final selector = TestViewStateNotifier<int>(const DataState<int>(0));

          final firstNotifier = TestViewStateNotifier<String>(
            const DataState<String>('same'),
          );

          final secondNotifier = TestViewStateNotifier<String>(
            const DataState<String>('same'),
          );

          final firstOwner = _ResolvedViewStateOwner('owner', firstNotifier);
          final secondOwner = _ResolvedViewStateOwner('owner', secondNotifier);

          var activeOwner = firstOwner;
          var collectionCount = 0;

          final buildValues = <int>[];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                listenables: () {
                  collectionCount++;

                  // Triggers recollection when the selector emits.
                  selector.watch;

                  final owner =
                      resolveMultiStateDependency<_ResolvedViewStateOwner>(
                        key: activeOwner.key,
                        resolve: (_) => activeOwner,
                        registerDependency: (_, _) {},
                      );

                  // Both owners expose the same ViewState.
                  owner.notifier.watch;

                  // Keep the combined value unchanged.
                  return 0;
                },
                builder: (_, state, _, _) {
                  buildValues.add(state);
                  return Text('$state');
                },
              ),
            ),
          );

          expect(collectionCount, 1);
          expect(buildValues, [0]);
          expect(firstNotifier.hasListeners, isTrue);

          // Replace the resolved object without changing its key.
          activeOwner = secondOwner;

          // Trigger _handleChange through the selector.
          selector.emit(const DataState<int>(1));
          await tester.pump();

          expect(collectionCount, 2);

          // The combined state did not change, but the resolved identity did.
          // Therefore, the engine must still schedule a rebuild.
          expect(buildValues, [0, 0]);

          expect(firstNotifier.hasListeners, isFalse);
          expect(secondNotifier.hasListeners, isTrue);

          await tester.pumpWidget(const SizedBox());

          selector.dispose();
          firstNotifier.dispose();
          secondNotifier.dispose();
        },
      );
    });
  });
}
