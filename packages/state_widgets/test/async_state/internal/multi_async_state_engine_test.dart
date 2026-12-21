import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/src/integration/resolve_multi_state_dependency.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';
import 'package:state_widgets/src/async_state/internal/multi_async_state_engine.dart';
import 'package:state_widgets/state_widgets.dart';

import '../../helpers/test_sources.dart';

class _ResolvedSourceOwner {
  const _ResolvedSourceOwner(this.key, this.source);

  final Object key;
  final TestAsyncSource<String> source;
}

class _ResolvedSourceOwnerScope extends InheritedWidget {
  const _ResolvedSourceOwnerScope({required this.owner, required super.child});

  final _ResolvedSourceOwner owner;

  @override
  bool updateShouldNotify(_ResolvedSourceOwnerScope oldWidget) {
    return !identical(owner, oldWidget.owner);
  }
}

/// The kind of state a presentation shows.
enum _Status { initial, loading, data, error }

_Status _status(AsyncStatePresentation<Object?> presentation) {
  return switch (presentation.state) {
    AsyncInitial() => _Status.initial,
    AsyncLoading() => _Status.loading,
    AsyncData() => _Status.data,
    AsyncError() => _Status.error,
  };
}

String? _loadingMessage(AsyncStatePresentation<Object?> presentation) {
  return switch (presentation.state) {
    AsyncLoading(:final String? message) => message,
    _ => null,
  };
}

double? _loadingProgress(AsyncStatePresentation<Object?> presentation) {
  return switch (presentation.state) {
    AsyncLoading(:final double? progress) => progress,
    _ => null,
  };
}

extension<T> on AsyncStatePresentation<T> {
  /// The combined value, which a data presentation carries.
  T get value => state.data;
}

MultiAsyncStateEngine<T> _engine<T>({
  required MultiStateSource<T> source,
  AsyncPresentationBuilder<T>? builder,
  AsyncPresentationListener<T>? listener,
  ListenWhen<T>? listenWhen,
  BuildWhen<T>? buildWhen,
  bool callListenerOnInit = false,
  Widget? child,
}) {
  return MultiAsyncStateEngine<T>(
    source: source,
    builder: builder,
    listener: listener,
    listenWhen: listenWhen,
    buildWhen: buildWhen,
    callListenerOnInit: callListenerOnInit,
    widgetName: 'MultiAsyncStateEngine',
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
  group('MultiAsyncStateEngine', () {
    group('state collection and subscriptions', () {
      testWidgets('collects the initial combined state once', (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );
        final List<String> buildStates = [];
        final List<_Status> aggregateStatuses = [];
        int collectionCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<AsyncState<String>>(
              source: () {
                collectionCount++;
                return source.watch;
              },
              builder: (_, presentation, _) {
                buildStates.add(presentation.value.data);
                aggregateStatuses.add(_status(presentation));
                return Text(presentation.value.data);
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, ['initial']);
        expect(aggregateStatuses, [_Status.data]);
        expect(find.text('initial'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets('updates aggregate when dependency access order changes', (
        tester,
      ) async {
        final TestAsyncSource<String> first = TestAsyncSource(
          const AsyncLoading('First'),
        );
        final TestAsyncSource<String> second = TestAsyncSource(
          const AsyncLoading('Second'),
        );

        bool reverseOrder = false;
        final List<String?> loadingMessages = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: () {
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
              listener: (_, presentation) {
                loadingMessages.add(_loadingMessage(presentation));
              },
              child: const SizedBox(),
            ),
          ),
        );

        expect(loadingMessages, isEmpty);

        // Change the callback's access order without changing its dependencies.
        reverseOrder = true;

        // This notification causes the callback to be collected again.
        second.emit(const AsyncLoading('Updated Second'));

        await tester.pump();

        expect(loadingMessages, ['Updated Second']);

        await tester.pumpWidget(const SizedBox());
        first.dispose();
        second.dispose();
      });

      testWidgets('collects each notification and batches builder rebuilds', (
        tester,
      ) async {
        final TestAsyncSource<String> first = TestAsyncSource(
          const AsyncData('first'),
        );
        final TestAsyncSource<String> second = TestAsyncSource(
          const AsyncData('second'),
        );

        final List<List<String>> buildValues = [];
        final List<List<String>> listenerValues = [];
        int collectionCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<List<AsyncState<String>>>(
              source: () {
                collectionCount++;
                return [first.watch, second.watch];
              },
              builder: (_, presentation, _) {
                buildValues.add([
                  for (final AsyncState<String> item in presentation.value)
                    item.data,
                ]);
                return const SizedBox();
              },
              listener: (_, presentation) {
                listenerValues.add([
                  for (final AsyncState<String> item in presentation.value)
                    item.data,
                ]);
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildValues, [
          ['first', 'second'],
        ]);
        expect(listenerValues, isEmpty);

        first.emit(const AsyncData('first-updated'));
        second.emit(const AsyncData('second-updated'));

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

      testWidgets('does not subscribe to the same source more than once', (
        tester,
      ) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );
        int collectionCount = 0;
        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<({AsyncState<String> first, AsyncState<String> second})>(
              source: () {
                collectionCount++;
                return (first: source.watch, second: source.watch);
              },
              builder: (_, _, _) {
                buildCount++;
                return const SizedBox();
              },
              listener: (_, _) => listenerCount++,
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildCount, 1);
        expect(listenerCount, 0);

        source.emit(const AsyncData('updated'));
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildCount, 2);
        expect(listenerCount, 1);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets(
        'replaces dependencies when the dependency graph changes during a notification',
        (tester) async {
          final TestAsyncSource<bool> selector = TestAsyncSource(
            const AsyncData(false),
          );
          final TestAsyncSource<String> first = TestAsyncSource(
            const AsyncData('first'),
          );
          final TestAsyncSource<String> second = TestAsyncSource(
            const AsyncData('second'),
          );

          final List<String> buildValues = [];
          final List<String> listenerValues = [];
          int collectionCount = 0;

          await tester.pumpWidget(
            _host(
              _engine<AsyncState<String>>(
                source: () {
                  collectionCount++;
                  final bool useSecond = selector.watch.data;
                  return useSecond ? second.watch : first.watch;
                },
                builder: (_, presentation, _) {
                  buildValues.add(presentation.value.data);
                  return Text(presentation.value.data);
                },
                listener: (_, presentation) =>
                    listenerValues.add(presentation.value.data),
              ),
            ),
          );

          expect(collectionCount, 1);
          expect(buildValues, ['first']);

          // Changing the selector causes the callback to watch second instead.
          selector.emit(const AsyncData(true));
          await tester.pump();

          expect(collectionCount, 2);
          expect(buildValues, ['first', 'second']);
          expect(listenerValues, ['second']);

          // The old dependency is no longer observed.
          first.emit(const AsyncData('stale update'));
          await tester.pump();

          expect(collectionCount, 2);
          expect(listenerValues, ['second']);

          // The newly selected dependency remains observed.
          second.emit(const AsyncData('second updated'));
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
          final TestAsyncSource<String> first = TestAsyncSource(
            const AsyncData('first'),
          );
          final TestAsyncSource<String> second = TestAsyncSource(
            const AsyncData('second'),
          );
          TestAsyncSource<String> active = first;
          late StateSetter updateParent;

          final List<String> buildValues = [];
          final List<String> listenerValues = [];
          int collectionCount = 0;

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  updateParent = setState;
                  return _engine<AsyncState<String>>(
                    source: () {
                      collectionCount++;
                      return active.watch;
                    },
                    builder: (_, presentation, _) {
                      buildValues.add(presentation.value.data);
                      return Text(presentation.value.data);
                    },
                    listener: (_, presentation) =>
                        listenerValues.add(presentation.value.data),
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

          first.emit(const AsyncData('stale update'));
          await tester.pump();

          expect(collectionCount, 2);
          expect(listenerValues, isEmpty);

          second.emit(const AsyncData('second updated'));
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
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );
        late StateSetter rebuildParent;
        final List<String> buildValues = [];
        final List<String> listenerValues = [];
        int collectionCount = 0;

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                rebuildParent = setState;
                return _engine<AsyncState<String>>(
                  source: () {
                    collectionCount++;
                    return source.watch;
                  },
                  builder: (_, presentation, _) {
                    buildValues.add(presentation.value.data);
                    return Text(presentation.value.data);
                  },
                  listener: (_, presentation) =>
                      listenerValues.add(presentation.value.data),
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

        source.emit(const AsyncData('updated'));
        await tester.pump();

        // One source event must produce one collection and one callback.
        expect(collectionCount, 3);
        expect(buildValues, ['initial', 'initial', 'updated']);
        expect(listenerValues, ['updated']);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });
    });

    group('listener delivery and rebuild scheduling', () {
      testWidgets('does not call the listener on initialization by default', (
        tester,
      ) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );
        final List<String> listenerValues = [];

        await tester.pumpWidget(
          _host(
            _engine<AsyncState<String>>(
              source: () => source.watch,
              listener: (_, presentation) =>
                  listenerValues.add(presentation.value.data),
              child: const SizedBox(),
            ),
          ),
        );

        await tester.pump();
        expect(listenerValues, isEmpty);

        source.emit(const AsyncData('updated'));
        await tester.pump();

        expect(listenerValues, ['updated']);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets('calls the initial listener with the initial aggregate', (
        tester,
      ) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading('Initial loading', 0.25),
        );
        final List<(String?, double?)> listenerSnapshots = [];

        await tester.pumpWidget(
          _host(
            _engine<AsyncState<String>>(
              source: () => source.watch,
              callListenerOnInit: true,
              listener: (_, presentation) {
                listenerSnapshots.add((
                  _loadingMessage(presentation),
                  _loadingProgress(presentation),
                ));
              },
              child: const SizedBox(),
            ),
          ),
        );

        await tester.pump();

        expect(listenerSnapshots, [('Initial loading', 0.25)]);

        source.emit(const AsyncLoading('Updated loading', 0.5));
        await tester.pump();

        expect(listenerSnapshots, [
          ('Initial loading', 0.25),
          ('Updated loading', 0.5),
        ]);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets('queues state changes triggered by the initial listener', (
        tester,
      ) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );

        final List<String> listenerValues = [];

        await tester.pumpWidget(
          _host(
            _engine<AsyncState<String>>(
              source: () => source.watch,
              callListenerOnInit: true,
              listener: (_, presentation) {
                listenerValues.add(presentation.value.data);

                if (presentation.value.data == 'initial') {
                  source.emit(const AsyncData('updated'));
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
        source.dispose();
      });

      testWidgets(
        'delivers the initial listener before notifications queued during the first build',
        (tester) async {
          final TestAsyncSource<String> source = TestAsyncSource(
            const AsyncData('initial'),
          );
          final List<(_Status, String?)> listenerSnapshots = [];
          final List<_Status> buildStatuses = [];

          await tester.pumpWidget(
            _host(
              _engine<AsyncState<String>>(
                source: () => source.watch,
                callListenerOnInit: true,
                builder: (_, presentation, child) {
                  buildStatuses.add(_status(presentation));
                  return child!;
                },
                listener: (_, presentation) {
                  listenerSnapshots.add((
                    _status(presentation),
                    _loadingMessage(presentation),
                  ));
                },
                child: _EmitOnMount(
                  onMount: () {
                    source.emit(const AsyncLoading('First update'));
                    source.emit(const AsyncLoading('Second update'));
                  },
                  child: const SizedBox(),
                ),
              ),
            ),
          );

          // Changes during the initial build are deferred into one rebuild.
          expect(buildStatuses, [_Status.data]);

          await tester.pump();

          expect(buildStatuses, [_Status.data, _Status.loading]);
          expect(listenerSnapshots, [
            (_Status.data, null),
            (_Status.loading, 'First update'),
            (_Status.loading, 'Second update'),
          ]);

          await tester.pumpWidget(const SizedBox());
          source.dispose();
        },
      );

      testWidgets('queues state changes triggered by a listener', (
        tester,
      ) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );
        final List<String> listenerValues = [];
        final List<String> buildValues = [];

        await tester.pumpWidget(
          _host(
            _engine<AsyncState<String>>(
              source: () => source.watch,
              builder: (_, presentation, _) {
                buildValues.add(presentation.value.data);
                return Text(presentation.value.data);
              },
              listener: (_, presentation) {
                listenerValues.add(presentation.value.data);
                if (presentation.value.data == 'first update') {
                  source.emit(const AsyncData('second update'));
                }
              },
            ),
          ),
        );

        source.emit(const AsyncData('first update'));
        await tester.pump();

        expect(listenerValues, ['first update', 'second update']);
        expect(buildValues.last, 'second update');
        expect(find.text('second update'), findsOneWidget);

        source.emit(const AsyncData('third update'));
        await tester.pump();

        expect(listenerValues, [
          'first update',
          'second update',
          'third update',
        ]);
        expect(buildValues.last, 'third update');

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets('listener-only mode preserves its child', (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );
        final List<String> listenerValues = [];

        await tester.pumpWidget(
          _host(
            _engine<AsyncState<String>>(
              source: () => source.watch,
              listener: (_, presentation) =>
                  listenerValues.add(presentation.value.data),
              child: const Text('Listener child'),
            ),
          ),
        );

        source.emit(const AsyncData('updated'));
        await tester.pump();

        expect(find.text('Listener child'), findsOneWidget);
        expect(listenerValues, ['updated']);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });
    });

    group('lifecycle and validation', () {
      testWidgets('removes state subscriptions when the engine is disposed', (
        tester,
      ) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );

        await tester.pumpWidget(
          _host(
            _engine<AsyncState<String>>(
              source: () => source.watch,
              builder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(source.hasSubscribers, isTrue);

        await tester.pumpWidget(const SizedBox());

        expect(source.hasSubscribers, isFalse);
        source.dispose();
      });

      testWidgets('asserts when no watched state source is collected', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            _engine<AsyncState<String>>(
              source: () => const AsyncData('data'),
              builder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(tester.takeException(), isA<AssertionError>());
      });

      testWidgets('rejects a callback that watches no source of AsyncState', (
        tester,
      ) async {
        final TestSource<String> field = TestSource('data');

        await tester.pumpWidget(
          _host(
            _engine<String>(
              source: () => field.watch,
              builder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(
          tester.takeException(),
          isA<StateError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('needs at least one source of AsyncState'),
              contains('StateBuilder.multi'),
            ),
          ),
        );

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });

      testWidgets(
        'cleans the collection scope when the source callback throws',
        (tester) async {
          final TestSource<String> field = TestSource('data');

          await tester.pumpWidget(
            _host(
              _engine<AsyncState<String>>(
                source: () {
                  field.watch;
                  throw StateError('Collection failed');
                },
                builder: (_, _, _) => const SizedBox(),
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
          expect(field.hasSubscribers, isFalse);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );
    });
    group('external package integration', () {
      testWidgets(
        'recollects sources when an inherited resolved dependency changes',
        (tester) async {
          final TestAsyncSource<String> firstSource = TestAsyncSource(
            const AsyncData('first'),
          );

          final TestAsyncSource<String> secondSource = TestAsyncSource(
            const AsyncData('second'),
          );

          final TestAsyncSource<String> thirdSource = TestAsyncSource(
            const AsyncData('third'),
          );

          final _ResolvedSourceOwner firstOwner = _ResolvedSourceOwner(
            'owner',
            firstSource,
          );

          final _ResolvedSourceOwner secondOwner = _ResolvedSourceOwner(
            'owner',
            secondSource,
          );

          final _ResolvedSourceOwner thirdOwner = _ResolvedSourceOwner(
            'replacement-owner',
            thirdSource,
          );

          _ResolvedSourceOwner activeOwner = firstOwner;
          late StateSetter updateOwner;

          final List<String> buildValues = [];

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (context, setState) {
                  updateOwner = setState;

                  return _ResolvedSourceOwnerScope(
                    owner: activeOwner,
                    child: _engine<AsyncState<String>>(
                      source: () {
                        final _ResolvedSourceOwner owner =
                            resolveMultiStateDependency<_ResolvedSourceOwner>(
                              key: activeOwner.key,
                              resolve: (context) {
                                return context
                                    .getInheritedWidgetOfExactType<
                                      _ResolvedSourceOwnerScope
                                    >()!
                                    .owner;
                              },
                              registerDependency: (context, value) {
                                context
                                    .dependOnInheritedWidgetOfExactType<
                                      _ResolvedSourceOwnerScope
                                    >();
                              },
                            );

                        return owner.source.watch;
                      },
                      builder: (_, presentation, _) {
                        buildValues.add(presentation.value.data);
                        return Text(presentation.value.data);
                      },
                    ),
                  );
                },
              ),
            ),
          );

          expect(find.text('first'), findsOneWidget);
          expect(firstSource.hasSubscribers, isTrue);

          // Same key, different resolved object.
          updateOwner(() {
            activeOwner = secondOwner;
          });
          await tester.pump();

          expect(find.text('second'), findsOneWidget);
          expect(firstSource.hasSubscribers, isFalse);
          expect(secondSource.hasSubscribers, isTrue);

          // Different key, same dependency count.
          updateOwner(() {
            activeOwner = thirdOwner;
          });
          await tester.pump();

          expect(find.text('third'), findsOneWidget);
          expect(secondSource.hasSubscribers, isFalse);
          expect(thirdSource.hasSubscribers, isTrue);

          expect(buildValues, ['first', 'second', 'third']);

          await tester.pumpWidget(const SizedBox());

          expect(thirdSource.hasSubscribers, isFalse);

          firstSource.dispose();
          secondSource.dispose();
          thirdSource.dispose();
        },
      );
      testWidgets(
        'schedules a rebuild when resolved dependency identity changes without a meaningful state change',
        (tester) async {
          final TestAsyncSource<int> selector = TestAsyncSource(
            const AsyncData(0),
          );

          final TestAsyncSource<String> firstSource = TestAsyncSource(
            const AsyncData('same'),
          );

          final TestAsyncSource<String> secondSource = TestAsyncSource(
            const AsyncData('same'),
          );

          final _ResolvedSourceOwner firstOwner = _ResolvedSourceOwner(
            'owner',
            firstSource,
          );
          final _ResolvedSourceOwner secondOwner = _ResolvedSourceOwner(
            'owner',
            secondSource,
          );

          _ResolvedSourceOwner activeOwner = firstOwner;
          int collectionCount = 0;

          final List<int> buildValues = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: () {
                  collectionCount++;

                  // Triggers recollection when the selector emits.
                  selector.watch;

                  final _ResolvedSourceOwner owner =
                      resolveMultiStateDependency<_ResolvedSourceOwner>(
                        key: activeOwner.key,
                        resolve: (_) => activeOwner,
                        registerDependency: (_, _) {},
                      );

                  // Both owners expose the same AsyncState.
                  owner.source.watch;

                  // Keep the combined value unchanged.
                  return 0;
                },
                builder: (_, presentation, _) {
                  buildValues.add(presentation.value);
                  return Text('${presentation.value}');
                },
              ),
            ),
          );

          expect(collectionCount, 1);
          expect(buildValues, [0]);
          expect(firstSource.hasSubscribers, isTrue);

          // Replace the resolved object without changing its key.
          activeOwner = secondOwner;

          // Trigger _handleChange through the selector.
          selector.emit(const AsyncData(1));
          await tester.pump();

          expect(collectionCount, 2);

          // The combined state did not change, but the resolved identity did.
          // Therefore, the engine must still schedule a rebuild.
          expect(buildValues, [0, 0]);

          expect(firstSource.hasSubscribers, isFalse);
          expect(secondSource.hasSubscribers, isTrue);

          await tester.pumpWidget(const SizedBox());

          selector.dispose();
          firstSource.dispose();
          secondSource.dispose();
        },
      );
    });
  });
}
