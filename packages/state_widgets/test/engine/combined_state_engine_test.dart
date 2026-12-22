// ignore_for_file: invalid_use_of_protected_member

import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets/src/integration/resolve_tracked_dependency.dart';
import 'package:state_widgets/src/engine/combined_state_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_sources.dart';
import '../helpers/test_widgets.dart';

class _ResolvedOwner {
  const _ResolvedOwner(this.key, this.value);

  final Object key;
  final int value;
}

class _ResolvedOwnerScope extends InheritedWidget {
  const _ResolvedOwnerScope({required this.owner, required super.child});

  final _ResolvedOwner owner;

  @override
  bool updateShouldNotify(_ResolvedOwnerScope oldWidget) {
    return !identical(owner, oldWidget.owner);
  }
}

CombinedStateEngine<T> _engine<T>({
  required T Function(BuildContext context) source,
  Widget Function(BuildContext context, T state, Widget? child)? builder,
  void Function(BuildContext context, T state)? listener,
  bool Function(T previous, T current)? listenWhen,
  bool Function(T previous, T current)? buildWhen,
  bool callListenerOnInit = false,
  Widget? child,
}) {
  return CombinedStateEngine<T>(
    source: source,
    builder: builder,
    listener: listener,
    listenWhen: listenWhen,
    buildWhen: buildWhen,
    callListenerOnInit: callListenerOnInit,
    widgetName: 'CombinedStateEngine',
    child: child,
  );
}

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

void main() {
  group('CombinedStateEngine', () {
    group('state collection', () {
      testWidgets('collects the initial value once', (tester) async {
        final TestSource<int> field = TestSource(5);
        final List<int> states = [];
        int collectionCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) {
                collectionCount++;
                return field.watch;
              },
              builder: (_, state, _) {
                states.add(state);
                return Text('$state');
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(states, [5]);
        expect(find.text('5'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });

      testWidgets(
        'collects once per notification and rebuilds with latest state',
        (tester) async {
          final TestSource<int> first = TestSource(0);
          final TestSource<int> second = TestSource(10);

          final List<(int, int)> buildStates = [];
          final List<(int, int)> listenerStates = [];

          int collectionCount = 0;

          await tester.pumpWidget(
            _host(
              _engine<(int, int)>(
                source: (_) {
                  collectionCount++;
                  return (first.watch, second.watch);
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          );

          expect(collectionCount, 1);
          expect(buildStates, [(0, 10)]);
          expect(listenerStates, isEmpty);

          first.state = 1;
          second.state = 11;

          // Each notification recollects and delivers its own combined state.
          expect(collectionCount, 3);
          expect(listenerStates, [(1, 10), (1, 11)]);

          await tester.pump();

          // The builder batches both notifications into one rebuild.
          expect(buildStates, [(0, 10), (1, 11)]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );

      testWidgets('supports a list of states for collection-style usage', (
        tester,
      ) async {
        final TestSource<int> first = TestSource(0);
        final TestSource<int> second = TestSource(10);
        final TestSource<int> third = TestSource(20);

        final List<List<int>> buildStates = [];
        final List<List<int>> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<List<int>>(
              source: (_) => [first.watch, second.watch, third.watch],
              builder: (_, state, _) {
                buildStates.add(state);
                return const SizedBox();
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        expect(buildStates, [
          [0, 10, 20],
        ]);
        expect(listenerStates, isEmpty);

        second.state = 11;
        await tester.pump();

        expect(listenerStates, [
          [0, 11, 20],
        ]);
        expect(buildStates, [
          [0, 10, 20],
          [0, 11, 20],
        ]);

        await tester.pumpWidget(const SizedBox());

        first.dispose();
        second.dispose();
        third.dispose();
      });

      testWidgets(
        'returns combined list in the same order as the source callback',
        (tester) async {
          final TestSource<int> first = TestSource(5);
          final TestSource<int> second = TestSource(7);

          final List<List<int>> buildStates = [];
          final List<List<int>> listenerStates = [];

          await tester.pumpWidget(
            _host(
              _engine<List<int>>(
                source: (_) => [first.watch, second.watch],
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, states) {
                  listenerStates.add(states);
                },
              ),
            ),
          );

          expect(buildStates, [
            [5, 7],
          ]);

          first.state = 6;
          await tester.pump();

          expect(listenerStates, [
            [6, 7],
          ]);

          expect(buildStates, [
            [5, 7],
            [6, 7],
          ]);

          second.state = 8;
          await tester.pump();

          expect(listenerStates, [
            [6, 7],
            [6, 8],
          ]);

          expect(buildStates, [
            [5, 7],
            [6, 7],
            [6, 8],
          ]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );

      testWidgets(
        'delivers each listener notification while batching builder rebuilds',
        (tester) async {
          final TestSource<int> first = TestSource(0);
          final TestSource<int> second = TestSource(10);

          final List<List<int>> buildStates = [];
          final List<List<int>> listenerStates = [];

          await tester.pumpWidget(
            _host(
              _engine<List<int>>(
                source: (_) => [first.watch, second.watch],
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, states) {
                  listenerStates.add(states);
                },
              ),
            ),
          );

          // First batch: two individual notifications.
          first.state = 1;
          second.state = 20;
          await tester.pump();

          // Second batch: another two individual notifications.
          first.state = 2;
          second.state = 30;
          await tester.pump();

          expect(listenerStates, [
            [1, 10],
            [1, 20],
            [2, 20],
            [2, 30],
          ]);

          // The builder rebuilds once per frame with the latest combined state.
          expect(buildStates, [
            [0, 10],
            [1, 20],
            [2, 30],
          ]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );

      testWidgets('supports a record as the combined state', (tester) async {
        final TestSource<int> first = TestSource(5);
        final TestSource<int> second = TestSource(7);

        final List<({int first, int second})> buildStates = [];
        final List<({int first, int second})> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<({int first, int second})>(
              source: (_) => (first: first.watch, second: second.watch),
              builder: (_, state, _) {
                buildStates.add(state);
                return const SizedBox();
              },
              listener: (_, state) {
                listenerStates.add(state);
              },
            ),
          ),
        );

        expect(buildStates, [(first: 5, second: 7)]);

        first.state = 6;
        await tester.pump();

        expect(listenerStates, [(first: 6, second: 7)]);

        second.state = 8;
        await tester.pump();

        expect(listenerStates, [(first: 6, second: 7), (first: 6, second: 8)]);

        expect(buildStates, [
          (first: 5, second: 7),
          (first: 6, second: 7),
          (first: 6, second: 8),
        ]);

        await tester.pumpWidget(const SizedBox());

        first.dispose();
        second.dispose();
      });

      testWidgets('supports a custom object as the combined state', (
        tester,
      ) async {
        final TestSource<int> first = TestSource(5);
        final TestSource<int> second = TestSource(7);

        final List<_CombinedState> buildStates = [];
        final List<_CombinedState> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<_CombinedState>(
              source: (_) => _CombinedState(
                first: first.watch,
                second: second.watch.isEven,
              ),
              builder: (_, state, _) {
                buildStates.add(state);
                return const SizedBox();
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        expect(buildStates, [const _CombinedState(first: 5, second: false)]);
        expect(listenerStates, isEmpty);

        first.state = 6;
        await tester.pump();

        second.state = 8;
        await tester.pump();

        expect(listenerStates, [
          const _CombinedState(first: 6, second: false),
          const _CombinedState(first: 6, second: true),
        ]);

        expect(buildStates, [
          const _CombinedState(first: 5, second: false),
          const _CombinedState(first: 6, second: false),
          const _CombinedState(first: 6, second: true),
        ]);

        await tester.pumpWidget(const SizedBox());

        first.dispose();
        second.dispose();
      });
      testWidgets('does not subscribe to the same source more than once', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(0);
        final List<(int, int)> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<(int, int)>(
              source: (_) => (field.watch, field.watch),
              listener: (_, state) => listenerStates.add(state),
              child: const SizedBox(),
            ),
          ),
        );

        field.state = 1;
        await tester.pump();

        expect(listenerStates, [(1, 1)]);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });

      testWidgets('replaces dependencies selected during collection', (
        tester,
      ) async {
        final TestSource<bool> selector = TestSource(false);
        final TestSource<int> first = TestSource(1);
        final TestSource<int> second = TestSource(10);
        final List<int> buildStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => selector.watch ? first.watch : second.watch,
              builder: (_, state, _) {
                buildStates.add(state);
                return const SizedBox();
              },
            ),
          ),
        );

        selector.state = true;
        await tester.pump();
        expect(buildStates, [10, 1]);

        second.state = 11;
        await tester.pump();
        expect(buildStates, [10, 1]);

        first.state = 2;
        await tester.pump();
        expect(buildStates, [10, 1, 2]);

        await tester.pumpWidget(const SizedBox());
        selector.dispose();
        first.dispose();
        second.dispose();
      });

      testWidgets(
        'updates dependencies when the dependency graph changes during a state change',
        (tester) async {
          final TestSource<int> sourceA = TestSource(0);
          final TestSource<int> sourceB = TestSource(100);

          final List<int> buildStates = [];
          final List<int> listenerStates = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: (_) {
                  if (sourceA.state.isEven) {
                    return sourceA.watch;
                  }

                  return sourceB.watch;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          );

          expect(buildStates, [0]);
          expect(listenerStates, isEmpty);

          // A changes from even to odd, so the dependency switches to B.
          sourceA.state = 1;
          await tester.pump();

          expect(listenerStates, [100]);
          expect(buildStates, [0, 100]);

          // A is no longer watched. Its change must not trigger collection.
          sourceA.state = 2;
          await tester.pump();

          expect(listenerStates, [100]);
          expect(buildStates, [0, 100]);

          // B changes. A is now even, so collection switches back to A.
          sourceB.state = 101;
          await tester.pump();

          expect(listenerStates, [100, 2]);
          expect(buildStates, [0, 100, 2]);

          // A is watched again. This change switches the dependency back to B.
          sourceA.state = 3;
          await tester.pump();

          expect(listenerStates, [100, 2, 101]);
          expect(buildStates, [0, 100, 2, 101]);

          await tester.pumpWidget(const SizedBox());

          sourceA.dispose();
          sourceB.dispose();
        },
      );
      testWidgets(
        'recollects multiple dependencies when the widget configuration changes',
        (tester) async {
          final TestSource<int> first = TestSource(0);
          final TestSource<int> second = TestSource(10);
          final TestSource<int> third = TestSource(100);

          List<TestSource<int>> activeFields = [first, second];

          late StateSetter updateParent;

          final List<List<int>> buildStates = [];
          final List<List<int>> listenerStates = [];

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  updateParent = setState;

                  return _engine<List<int>>(
                    source: (_) => [
                      for (final TestSource<int> field in activeFields)
                        field.watch,
                    ],
                    builder: (_, state, _) {
                      buildStates.add(state);
                      return const SizedBox();
                    },
                    listener: (_, state) {
                      listenerStates.add(state);
                    },
                  );
                },
              ),
            ),
          );

          expect(buildStates, [
            [0, 10],
          ]);
          expect(listenerStates, isEmpty);

          // Both initial dependencies should notify independently.
          first.state = 1;
          await tester.pump();

          second.state = 11;
          await tester.pump();

          expect(listenerStates, [
            [1, 10],
            [1, 11],
          ]);

          // Replace the first dependency while retaining the second.
          updateParent(() {
            activeFields = [third, second];
          });
          await tester.pump();

          expect(buildStates.last, [100, 11]);

          // The removed dependency must have no remaining subscription.
          expect(first.hasSubscribers, isFalse);

          // Retained and newly added dependencies must remain subscribed.
          expect(second.hasSubscribers, isTrue);
          expect(third.hasSubscribers, isTrue);

          // Replacing dependencies should not itself notify the listener.
          expect(listenerStates, [
            [1, 10],
            [1, 11],
          ]);

          // The removed dependency must no longer trigger updates.
          first.state = 2;
          await tester.pump();

          expect(buildStates.last, [100, 11]);
          expect(listenerStates, [
            [1, 10],
            [1, 11],
          ]);

          // The newly selected dependency must trigger updates.
          third.state = 101;
          await tester.pump();

          expect(buildStates.last, [101, 11]);
          expect(listenerStates.last, [101, 11]);

          // The retained dependency must continue triggering updates.
          second.state = 12;
          await tester.pump();

          expect(buildStates.last, [101, 12]);
          expect(listenerStates.last, [101, 12]);

          await tester.pumpWidget(const SizedBox());
          expect(first.hasSubscribers, isFalse);
          expect(second.hasSubscribers, isFalse);
          expect(third.hasSubscribers, isFalse);
          first.dispose();
          second.dispose();
          third.dispose();
        },
      );

      testWidgets(
        'uses updated filters and child when widget configuration changes',
        (tester) async {
          final TestSource<int> field = TestSource(0);

          const Key initialChildKey = Key('initial_child');
          const Key updatedChildKey = Key('updated_child');

          bool useUpdatedConfiguration = false;
          late StateSetter updateParent;

          final List<(int, int)> oldListenTransitions = [];
          final List<(int, int)> oldRebuildTransitions = [];

          final List<(int, int)> newListenTransitions = [];
          final List<(int, int)> newRebuildTransitions = [];

          final List<int> buildStates = [];
          final List<int> listenerStates = [];

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  updateParent = setState;

                  final bool Function(int, int) listenWhen =
                      useUpdatedConfiguration
                      ? (previous, current) {
                          newListenTransitions.add((previous, current));
                          return true;
                        }
                      : (previous, current) {
                          oldListenTransitions.add((previous, current));
                          return false;
                        };

                  final bool Function(int, int) buildWhen =
                      useUpdatedConfiguration
                      ? (previous, current) {
                          newRebuildTransitions.add((previous, current));
                          return true;
                        }
                      : (previous, current) {
                          oldRebuildTransitions.add((previous, current));
                          return false;
                        };

                  return _engine<int>(
                    source: (_) => field.watch,
                    listenWhen: listenWhen,
                    buildWhen: buildWhen,
                    builder: (_, state, child) {
                      buildStates.add(state);

                      return Column(children: [child!, Text('$state')]);
                    },
                    listener: (_, state) {
                      listenerStates.add(state);
                    },
                    child: useUpdatedConfiguration
                        ? const SizedBox(key: updatedChildKey)
                        : const SizedBox(key: initialChildKey),
                  );
                },
              ),
            ),
          );

          expect(buildStates, [0]);
          expect(find.byKey(initialChildKey), findsOneWidget);

          // Both original filters reject this transition.
          field.state = 1;
          await tester.pump();

          expect(oldListenTransitions, [(0, 1)]);
          expect(oldRebuildTransitions, [(0, 1)]);
          expect(listenerStates, isEmpty);
          expect(buildStates, [0]);

          // Update the existing engine's widget configuration.
          updateParent(() {
            useUpdatedConfiguration = true;
          });
          await tester.pump();

          expect(find.byKey(initialChildKey), findsNothing);
          expect(find.byKey(updatedChildKey), findsOneWidget);

          // The parent update rebuilds with the current state.
          expect(buildStates, [0, 1]);
          expect(listenerStates, isEmpty);

          // The new filters must receive the updated baseline.
          field.state = 2;
          await tester.pump();

          expect(oldListenTransitions, [(0, 1)]);
          expect(oldRebuildTransitions, [(0, 1)]);

          expect(newListenTransitions, [(1, 2)]);
          expect(newRebuildTransitions, [(1, 2)]);

          expect(listenerStates, [2]);
          expect(buildStates, [0, 1, 2]);
          expect(find.text('2'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );

      testWidgets(
        'rebuilds with newly collected state when buildWhen rejects state changes',
        (tester) async {
          final TestSource<int> first = TestSource(10);
          final TestSource<int> second = TestSource(30);

          List<TestSource<int>> activeFields = [first];

          late StateSetter updateParent;

          int collectionCount = 0;
          final List<List<int>> buildStates = [];
          final List<(List<int>, List<int>)> rebuildTransitions = [];

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  updateParent = setState;

                  return _engine<List<int>>(
                    source: (_) {
                      collectionCount++;
                      return [
                        for (final TestSource<int> field in activeFields)
                          field.watch,
                      ];
                    },
                    buildWhen: (previous, current) {
                      rebuildTransitions.add((previous, current));
                      return false;
                    },
                    builder: (_, state, _) {
                      buildStates.add(state);
                      return Text('$state');
                    },
                  );
                },
              ),
            ),
          );

          // Initial collection and build.
          expect(collectionCount, 1);
          expect(buildStates, [
            [10],
          ]);
          expect(rebuildTransitions, isEmpty);

          // Replace the dependency through a parent rebuild.
          // This configuration change must update the builder even though
          // buildWhen returns false.
          updateParent(() {
            activeFields = [second];
          });
          await tester.pump();

          expect(collectionCount, 2);
          expect(buildStates, [
            [10],
            [30],
          ]);
          expect(rebuildTransitions, isEmpty);

          // A normal state notification from the new dependency is filtered.
          second.state = 31;
          await tester.pump();

          expect(collectionCount, 3);
          expect(buildStates, [
            [10],
            [30],
          ]);

          expect(rebuildTransitions, hasLength(1));
          expect(rebuildTransitions.single.$1, [30]);
          expect(rebuildTransitions.single.$2, [31]);

          // The removed dependency must no longer trigger collection or rebuild.
          first.state = 11;
          await tester.pump();

          expect(collectionCount, 3);
          expect(buildStates, [
            [10],
            [30],
          ]);

          // No additional buildWhen call should have occurred.
          expect(rebuildTransitions, hasLength(1));
          expect(rebuildTransitions.single.$1, [30]);
          expect(rebuildTransitions.single.$2, [31]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );
      testWidgets(
        'does not rebuild or listen when a dependency leaves combined state unchanged',
        (tester) async {
          final TestSource<int> trigger = TestSource(0);
          final TestSource<int> value = TestSource(7);
          final List<int> buildStates = [];
          final List<int> listenerStates = [];
          int collectionCount = 0;

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: (_) {
                  collectionCount++;
                  trigger.watch;
                  return value.watch;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          );

          expect(collectionCount, 1);
          expect(buildStates, [7]);
          expect(listenerStates, isEmpty);

          // The trigger is a dependency, but it does not affect the result.
          trigger.state = 1;
          await tester.pump();

          expect(collectionCount, 2);
          expect(buildStates, [7]);
          expect(listenerStates, isEmpty);

          // The actual combined value still updates normally.
          value.state = 8;
          await tester.pump();

          expect(collectionCount, 3);
          expect(buildStates, [7, 8]);
          expect(listenerStates, [8]);

          await tester.pumpWidget(const SizedBox());
          trigger.dispose();
          value.dispose();
        },
      );

      testWidgets('rebuilds and listens only when the selected part changes', (
        tester,
      ) async {
        final TestSource<CombinedData> source = TestSource(
          const CombinedData(),
        );
        final List<String> buildStates = [];
        final List<String> listenerStates = [];
        int collectionCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<String>(
              source: (_) {
                collectionCount++;
                return source.watch.query;
              },
              builder: (_, query, _) {
                buildStates.add(query);
                return const SizedBox();
              },
              listener: (_, query) => listenerStates.add(query),
            ),
          ),
        );

        source.state = source.state.copyWith(filter: 'fruit');
        await tester.pump();
        source.state = source.state.copyWith(data: ['apple']);
        await tester.pump();

        // The callback ran for both changes, but the query stayed the same.
        expect(collectionCount, 3);
        expect(buildStates, ['']);
        expect(listenerStates, isEmpty);

        source.state = source.state.copyWith(query: 'app');
        await tester.pump();

        expect(buildStates, ['', 'app']);
        expect(listenerStates, ['app']);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets('rebuilds on every change when the callback returns a new '
          'list', (tester) async {
        final TestSource<CombinedData> source = TestSource(
          const CombinedData(data: ['apple']),
        );
        int buildCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<List<String>>(
              source: (_) => source.watch.data.toList(),
              builder: (_, _, _) {
                buildCount++;
                return const SizedBox();
              },
            ),
          ),
        );

        // Lists compare by identity, so an equal new list is still a change.
        source.state = source.state.copyWith(filter: 'fruit');
        await tester.pump();

        expect(buildCount, 2);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });
    });

    group('builder and listener', () {
      testWidgets('applies listenWhen and buildWhen independently', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(0);
        final List<int> buildStates = [];
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              listenWhen: (_, current) => current.isOdd,
              buildWhen: (_, current) => current.isEven,
              builder: (_, state, _) {
                buildStates.add(state);
                return const SizedBox();
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        field.state = 1;
        await tester.pump();
        field.state = 2;
        await tester.pump();

        expect(buildStates, [0, 2]);
        expect(listenerStates, [1]);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });

      testWidgets(
        'evaluates listenWhen and buildWhen independently using the latest state',
        (tester) async {
          final TestSource<int> field = TestSource(0);

          final List<int> buildStates = [];
          final List<int> listenerStates = [];

          final List<(int, int)> listenTransitions = [];
          final List<(int, int)> rebuildTransitions = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: (_) => field.watch,
                listenWhen: (previous, current) {
                  listenTransitions.add((previous, current));
                  return current.isOdd;
                },
                buildWhen: (previous, current) {
                  rebuildTransitions.add((previous, current));
                  return current.isEven;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return Text('$state');
                },
                listener: (_, state) {
                  listenerStates.add(state);
                },
              ),
            ),
          );

          expect(buildStates, [0]);
          expect(listenerStates, isEmpty);
          expect(listenTransitions, isEmpty);
          expect(rebuildTransitions, isEmpty);

          // listenWhen accepts 1; buildWhen rejects it.
          field.state = 1;
          await tester.pump();

          expect(listenTransitions, [(0, 1)]);
          expect(rebuildTransitions, [(0, 1)]);
          expect(listenerStates, [1]);
          expect(buildStates, [0]);

          // listenWhen rejects 2; buildWhen accepts it.
          field.state = 2;
          await tester.pump();

          expect(listenTransitions, [(0, 1), (1, 2)]);
          expect(rebuildTransitions, [(0, 1), (1, 2)]);
          expect(listenerStates, [1]);
          expect(buildStates, [0, 2]);
          expect(find.text('2'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );

      testWidgets(
        'calls listenWhen and buildWhen with previous and current combined states',
        (tester) async {
          final TestSource<int> first = TestSource(0);
          final TestSource<int> second = TestSource(10);

          final List<(List<int>, List<int>)> listenTransitions = [];
          final List<(List<int>, List<int>)> rebuildTransitions = [];

          final List<List<int>> buildStates = [];
          final List<List<int>> listenerStates = [];

          await tester.pumpWidget(
            _host(
              _engine<List<int>>(
                source: (_) => [first.watch, second.watch],
                listenWhen: (previous, current) {
                  listenTransitions.add((previous, current));
                  return true;
                },
                buildWhen: (previous, current) {
                  rebuildTransitions.add((previous, current));
                  return true;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) {
                  listenerStates.add(state);
                },
              ),
            ),
          );

          expect(buildStates, [
            [0, 10],
          ]);

          // First transition: [0, 10] -> [1, 10].
          first.state = 1;
          await tester.pump();

          // Second transition: [1, 10] -> [2, 10].
          first.state = 2;
          await tester.pump();

          // Verify listenWhen transitions.
          expect(listenTransitions, hasLength(2));

          expect(listenTransitions[0].$1, [0, 10]);
          expect(listenTransitions[0].$2, [1, 10]);

          expect(listenTransitions[1].$1, [1, 10]);
          expect(listenTransitions[1].$2, [2, 10]);

          // Verify buildWhen transitions.
          expect(rebuildTransitions, hasLength(2));

          expect(rebuildTransitions[0].$1, [0, 10]);
          expect(rebuildTransitions[0].$2, [1, 10]);

          expect(rebuildTransitions[1].$1, [1, 10]);
          expect(rebuildTransitions[1].$2, [2, 10]);

          expect(listenerStates, [
            [1, 10],
            [2, 10],
          ]);

          expect(buildStates, [
            [0, 10],
            [1, 10],
            [2, 10],
          ]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );

      testWidgets(
        'delivers every notification and rebuilds with latest combined state when listenWhen returns true',
        (tester) async {
          final TestSource<int> first = TestSource(0);
          final TestSource<int> second = TestSource(10);

          final List<List<int>> buildStates = [];
          final List<List<int>> listenerStates = [];

          await tester.pumpWidget(
            _host(
              _engine<List<int>>(
                source: (_) => [first.watch, second.watch],
                listenWhen: (_, _) => true,
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          );

          expect(buildStates, [
            [0, 10],
          ]);

          // Both listener notifications should be delivered,
          // while the builder should rebuild with the latest combined state.
          first.state = 1;
          second.state = 20;
          await tester.pump();

          expect(listenerStates, [
            [1, 10],
            [1, 20],
          ]);

          expect(buildStates, [
            [0, 10],
            [1, 20],
          ]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );
      testWidgets(
        'filters listener notifications while rebuilding for collection-state changes',
        (tester) async {
          final TestSource<List<String>> source = TestSource(['initial']);

          final List<List<String>> buildStates = [];
          final List<List<String>> listenerStates = [];

          await tester.pumpWidget(
            _host(
              _engine<List<String>>(
                source: (_) => source.watch,
                listenWhen: (previous, current) {
                  return previous.first.length != current.first.length;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          );

          expect(buildStates, [
            ['initial'],
          ]);
          expect(listenerStates, isEmpty);

          // The contents have the same length.
          // Builder updates, but listenWhen rejects the notification.
          source.state = ['initial'];
          await tester.pump();

          expect(listenerStates, isEmpty);
          expect(buildStates, [
            ['initial'],
            ['initial'],
          ]);

          // The contents now have a different length.
          // Both builder and listener should update.
          source.state = ['changed_longer_string'];
          await tester.pump();

          expect(listenerStates, [
            ['changed_longer_string'],
          ]);

          expect(buildStates, [
            ['initial'],
            ['initial'],
            ['changed_longer_string'],
          ]);

          await tester.pumpWidget(const SizedBox());
          source.dispose();
        },
      );
      testWidgets(
        'filters listener notifications while rebuilding for every combined-state change',
        (tester) async {
          final TestSource<int> first = TestSource(0);
          final TestSource<int> second = TestSource(10);

          final List<List<int>> buildStates = [];
          final List<List<int>> listenerStates = [];

          int listenWhenCallCount = 0;

          await tester.pumpWidget(
            _host(
              _engine<List<int>>(
                source: (_) => [first.watch, second.watch],
                listenWhen: (_, current) {
                  listenWhenCallCount++;
                  return current[0].isEven && current[1].isEven;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          );

          expect(buildStates, [
            [0, 10],
          ]);

          first.state = 1;
          await tester.pump();

          expect(listenerStates, isEmpty);
          expect(listenWhenCallCount, 1);

          first.state = 2;
          await tester.pump();

          expect(listenerStates, [
            [2, 10],
          ]);
          expect(listenWhenCallCount, 2);

          second.state = 11;
          await tester.pump();

          expect(listenerStates, [
            [2, 10],
          ]);
          expect(listenWhenCallCount, 3);

          second.state = 12;
          await tester.pump();

          expect(listenerStates, [
            [2, 10],
            [2, 12],
          ]);
          expect(listenWhenCallCount, 4);

          expect(buildStates, [
            [0, 10],
            [1, 10],
            [2, 10],
            [2, 11],
            [2, 12],
          ]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );
      testWidgets('batches synchronous rebuilds but delivers each listener', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(0);
        final List<int> buildStates = [];
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              builder: (_, state, _) {
                buildStates.add(state);
                return const SizedBox();
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        field.state = 1;
        field.state = 2;

        expect(listenerStates, [1, 2]);
        await tester.pump();
        expect(buildStates, [0, 2]);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });

      testWidgets(
        'filters listener notifications while allowing builder rebuilds',
        (tester) async {
          final TestSource<int> first = TestSource(0);
          final TestSource<int> second = TestSource(10);

          final List<List<int>> buildStates = [];
          final List<List<int>> listenerStates = [];

          int listenWhenCallCount = 0;

          await tester.pumpWidget(
            _host(
              _engine<List<int>>(
                source: (_) => [first.watch, second.watch],
                listenWhen: (_, _) {
                  listenWhenCallCount++;
                  return false;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          );

          expect(buildStates, [
            [0, 10],
          ]);

          // Both notifications are filtered from the listener.
          first.state = 1;
          second.state = 20;
          await tester.pump();

          expect(listenerStates, isEmpty);
          expect(listenWhenCallCount, 2);

          // Builder still receives the latest combined state.
          expect(buildStates, [
            [0, 10],
            [1, 20],
          ]);

          first.state = 2;
          second.state = 30;
          await tester.pump();

          expect(listenerStates, isEmpty);
          expect(listenWhenCallCount, 4);

          expect(buildStates, [
            [0, 10],
            [1, 20],
            [2, 30],
          ]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );

      testWidgets(
        'calls the initial listener when callListenerOnInit is true',
        (tester) async {
          final TestSource<int> field = TestSource(5);
          final List<int> listenerStates = [];

          await tester.pumpWidget(
            _engine<int>(
              source: (_) => field.watch,
              callListenerOnInit: true,
              listener: (_, state) => listenerStates.add(state),
              child: const SizedBox(),
            ),
          );

          await tester.pump();
          expect(listenerStates, [5]);

          field.state = 6;
          await tester.pump();
          expect(listenerStates, [5, 6]);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );

      testWidgets('listener-only mode preserves its child', (tester) async {
        final TestSource<int> field = TestSource(0);
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              listener: (_, state) => listenerStates.add(state),
              child: const Text('Listener child'),
            ),
          ),
        );

        field.state = 1;
        await tester.pump();

        expect(find.text('Listener child'), findsOneWidget);
        expect(listenerStates, [1]);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });
    });

    group('initial listener queueing', () {
      testWidgets('does not call the initial listener by default', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(5);
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              listener: (_, state) => listenerStates.add(state),
              child: const SizedBox(),
            ),
          ),
        );

        await tester.pump();

        expect(listenerStates, isEmpty);

        // Normal state notifications must still reach the listener.
        field.state = 6;
        await tester.pump();

        expect(listenerStates, [6]);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });
      testWidgets(
        'delivers the initial listener before queued notifications in order',
        (tester) async {
          final TestSource<int> field = TestSource(0);
          final List<int> states = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: (_) => field.watch,
                callListenerOnInit: true,
                listener: (_, state) => states.add(state),
                child: StateChangeDuringInit(
                  onInit: () {
                    field
                      ..state = 1
                      ..state = 2
                      ..state = 3;
                  },
                ),
              ),
            ),
          );

          await tester.pump();

          expect(states, [0, 1, 2, 3]);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );

      testWidgets('clears queued notifications when initial listener throws', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(0);
        final List<int> states = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              callListenerOnInit: true,
              listener: (_, state) {
                if (state == 0) {
                  throw StateError('initial listener failed');
                }

                states.add(state);
              },
              child: StateChangeDuringInit(
                onInit: () {
                  field
                    ..state = 1
                    ..state = 2;
                },
              ),
            ),
          ),
        );

        final Object? exception = tester.takeException();

        expect(exception, isA<StateError>());
        expect((exception as StateError).message, 'initial listener failed');

        field.state = 3;
        await tester.pump();

        // The queued notifications 1 and 2 were cleared.
        expect(states, [3]);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });

      testWidgets(
        'clears remaining queued notifications when a queued listener throws',
        (tester) async {
          final TestSource<int> field = TestSource(0);
          final List<int> states = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: (_) => field.watch,
                callListenerOnInit: true,
                listener: (_, state) {
                  if (state == 1) {
                    throw StateError('queued listener failed');
                  }

                  states.add(state);
                },
                child: StateChangeDuringInit(
                  onInit: () {
                    field
                      ..state = 1
                      ..state = 2;
                  },
                ),
              ),
            ),
          );

          final Object? exception = tester.takeException();

          expect(exception, isA<StateError>());
          expect((exception as StateError).message, 'queued listener failed');

          field.state = 3;
          await tester.pump();

          // Initial 0 ran, 1 threw, and remaining queued 2 was cleared.
          expect(states, [0, 3]);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );

      testWidgets('queues state changes triggered by the initial listener', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(0);
        final List<int> states = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              callListenerOnInit: true,
              listener: (_, state) {
                states.add(state);

                if (state == 0) {
                  field.state = 1;
                }
              },
              child: const SizedBox(),
            ),
          ),
        );

        await tester.pump();

        expect(states, [0, 1]);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });
    });

    group('listener reentrancy', () {
      testWidgets(
        'handles state changes triggered by a normal listener notification',
        (tester) async {
          final TestSource<int> field = TestSource(0);

          final List<int> buildStates = [];
          final List<int> listenerStates = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: (_) => field.watch,
                builder: (_, state, _) {
                  buildStates.add(state);
                  return Text('$state');
                },
                listener: (_, state) {
                  listenerStates.add(state);

                  if (state == 1) {
                    field.state = 2;
                  }
                },
              ),
            ),
          );

          field.state = 1;
          await tester.pump();

          // Both the original and listener-triggered notifications are delivered.
          expect(listenerStates, [1, 2]);

          // The builder eventually reflects the latest state.
          expect(buildStates.last, 2);
          expect(find.text('2'), findsOneWidget);

          // The engine continues processing subsequent notifications normally.
          field.state = 3;
          await tester.pump();

          expect(listenerStates, [1, 2, 3]);
          expect(buildStates.last, 3);
          expect(find.text('3'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );
    });
    group('filtering and state baselines', () {
      testWidgets(
        'filters queued listener notifications and advances the previous-state baseline',
        (tester) async {
          final TestSource<int> field = TestSource(0);
          final List<int> states = [];

          final List<(int, int)> transitions = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: (_) => field.watch,
                callListenerOnInit: true,
                listenWhen: (previous, current) {
                  transitions.add((previous, current));
                  return current.isEven;
                },
                listener: (_, state) => states.add(state),
                child: StateChangeDuringInit(
                  onInit: () {
                    field
                      ..state = 1
                      ..state = 2
                      ..state = 3;
                  },
                ),
              ),
            ),
          );

          await tester.pump();

          expect(transitions, [(0, 1), (1, 2), (2, 3)]);

          // The initial callback is always delivered.
          // Normal notifications are filtered.
          expect(states, [0, 2]);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );

      testWidgets(
        'does not invoke filters initially and advances their baselines when events are filtered',
        (tester) async {
          final TestSource<int> field = TestSource(0);

          final List<int> buildStates = [];
          final List<int> listenerStates = [];

          final List<(int, int)> listenTransitions = [];
          final List<(int, int)> rebuildTransitions = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: (_) => field.watch,
                listenWhen: (previous, current) {
                  listenTransitions.add((previous, current));
                  return current == 2;
                },
                buildWhen: (previous, current) {
                  rebuildTransitions.add((previous, current));
                  return current == 2;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return const SizedBox();
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          );

          // Neither filter should run during the initial build.
          expect(listenTransitions, isEmpty);
          expect(rebuildTransitions, isEmpty);

          field.state = 1;
          await tester.pump();

          // Both filters reject state 1.
          expect(buildStates, [0]);
          expect(listenerStates, isEmpty);

          field.state = 2;
          await tester.pump();

          // The previous-state baseline must have advanced to 1,
          // despite the previous event being rejected.
          expect(listenTransitions, [(0, 1), (1, 2)]);
          expect(rebuildTransitions, [(0, 1), (1, 2)]);

          expect(buildStates, [0, 2]);
          expect(listenerStates, [2]);

          await tester.pumpWidget(const SizedBox());
          field.dispose();
        },
      );
    });

    group('builder scheduling', () {
      testWidgets('defers rebuild when a watched source changes during build', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(0);
        final List<int> states = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              builder: (_, state, child) {
                states.add(state);

                return Column(children: [Text('$state'), child!]);
              },
              child: StateChangeDuringInit(
                onInit: () {
                  field.state = 1;
                },
              ),
            ),
          ),
        );

        // The rebuild must be deferred until after the initial build completes.
        expect(states, [0]);

        await tester.pump();

        expect(states, [0, 1]);
        expect(find.text('1'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });

      testWidgets('coalesces multiple rebuild requests during the same build', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(0);
        final List<int> states = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              builder: (_, state, child) {
                states.add(state);

                return Column(children: [Text('$state'), child!]);
              },
              child: StateChangeDuringInit(
                onInit: () {
                  field
                    ..state = 1
                    ..state = 2
                    ..state = 3;
                },
              ),
            ),
          ),
        );

        expect(states, [0]);

        await tester.pump();

        // One deferred rebuild should use the latest state.
        expect(states, [0, 3]);
        expect(find.text('3'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });
    });

    testWidgets(
      'passes child to builder and preserves it across state changes',
      (tester) async {
        final TestSource<int> field = TestSource(0);

        int builderBuildCount = 0;
        int childBuildCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              builder: (_, state, child) {
                builderBuildCount++;

                return Column(children: [child!, Text('State: $state')]);
              },
              child: StatefulBuilder(
                builder: (_, _) {
                  childBuildCount++;
                  return const Text('Child');
                },
              ),
            ),
          ),
        );

        expect(builderBuildCount, 1);
        expect(childBuildCount, 1);
        expect(find.text('Child'), findsOneWidget);

        field.state = 1;
        await tester.pump();

        expect(builderBuildCount, 2);
        expect(childBuildCount, 1);
        expect(find.text('Child'), findsOneWidget);
        expect(find.text('State: 1'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      },
    );

    testWidgets('does not duplicate subscriptions when parent rebuilds', (
      tester,
    ) async {
      final TestSource<int> field = TestSource(0);

      late StateSetter rebuildParent;

      int collectionCount = 0;

      final List<int> buildStates = [];
      final List<int> listenerStates = [];

      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (_, setState) {
              rebuildParent = setState;

              return _engine<int>(
                source: (_) {
                  collectionCount++;
                  return field.watch;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return Text('$state');
                },
                listener: (_, state) {
                  listenerStates.add(state);
                },
              );
            },
          ),
        ),
      );

      expect(collectionCount, 1);
      expect(buildStates, [0]);
      expect(listenerStates, isEmpty);

      rebuildParent(() {});
      await tester.pump();

      expect(collectionCount, 2);
      expect(listenerStates, isEmpty);

      field.state = 1;
      await tester.pump();

      // The event should be processed by exactly one subscription.
      expect(collectionCount, 3);
      expect(listenerStates, [1]);
      expect(buildStates, [0, 0, 1]);

      await tester.pumpWidget(const SizedBox());
      field.dispose();
    });

    testWidgets(
      'updates dependencies when the collection is mutated in place and resets filter baselines',
      (tester) async {
        final TestSource<int> first = TestSource(1);
        final TestSource<int> second = TestSource(10);

        final List<TestSource<int>> activeFields = [first];

        late StateSetter updateParent;

        int collectionCount = 0;

        final List<List<int>> buildStates = [];
        final List<List<int>> listenerStates = [];

        final List<(List<int>, List<int>)> listenTransitions = [];
        final List<(List<int>, List<int>)> rebuildTransitions = [];

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateParent = setState;

                return _engine<List<int>>(
                  source: (_) {
                    collectionCount++;
                    return [
                      for (final TestSource<int> field in activeFields)
                        field.watch,
                    ];
                  },
                  listenWhen: (previous, current) {
                    listenTransitions.add((previous, current));
                    return true;
                  },
                  buildWhen: (previous, current) {
                    rebuildTransitions.add((previous, current));
                    return true;
                  },
                  builder: (_, state, _) {
                    buildStates.add(state);
                    return const SizedBox();
                  },
                  listener: (_, state) => listenerStates.add(state),
                );
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, [
          [1],
        ]);

        // Mutate the same collection instead of replacing the list.
        updateParent(() {
          activeFields[0] = second;
        });
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates, [
          [1],
          [10],
        ]);

        // Dependency replacement itself is not a state-change event.
        expect(listenTransitions, isEmpty);
        expect(rebuildTransitions, isEmpty);
        expect(listenerStates, isEmpty);

        // The removed dependency must no longer trigger notifications.
        first.state = 2;
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates, [
          [1],
          [10],
        ]);

        // The new dependency must still be observed.
        second.state = 11;
        await tester.pump();

        expect(collectionCount, 3);

        // The new dependency's state is the previous-state baseline.
        expect(listenTransitions, hasLength(1));
        expect(listenTransitions.single.$1, [10]);
        expect(listenTransitions.single.$2, [11]);

        expect(rebuildTransitions, hasLength(1));
        expect(rebuildTransitions.single.$1, [10]);
        expect(rebuildTransitions.single.$2, [11]);

        expect(listenerStates, [
          [11],
        ]);
        expect(buildStates, [
          [1],
          [10],
          [11],
        ]);

        await tester.pumpWidget(const SizedBox());
        first.dispose();
        second.dispose();
      },
    );

    testWidgets(
      'does not call listener when dependencies change during widget update',
      (tester) async {
        final TestSource<int> first = TestSource(10);
        final TestSource<int> second = TestSource(20);
        final TestSource<int> replacement = TestSource(30);

        List<TestSource<int>> activeFields = [first, second];

        late StateSetter updateParent;

        final List<List<int>> listenerStates = [];

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateParent = setState;

                return _engine<List<int>>(
                  source: (_) => [
                    for (final TestSource<int> field in activeFields)
                      field.watch,
                  ],
                  listenWhen: (_, _) => true,
                  listener: (_, state) => listenerStates.add(state),
                  child: const SizedBox(),
                );
              },
            ),
          ),
        );

        // A normal state change should notify the listener.
        first.state = 11;
        await tester.pump();

        expect(listenerStates, [
          [11, 20],
        ]);

        // Changing the dependencies through a parent rebuild
        // must not invoke the listener.
        updateParent(() {
          activeFields = [replacement];
        });
        await tester.pump();

        expect(listenerStates, [
          [11, 20],
        ]);

        // A subsequent notification from the replacement
        // dependency must still invoke the listener.
        replacement.state = 31;
        await tester.pump();

        expect(listenerStates, [
          [11, 20],
          [31],
        ]);

        await tester.pumpWidget(const SizedBox());

        first.dispose();
        second.dispose();
        replacement.dispose();
      },
    );

    testWidgets(
      'does not call the initial listener again when dependencies change at runtime',
      (tester) async {
        final TestSource<int> first = TestSource(1);
        final TestSource<int> second = TestSource(5);

        TestSource<int> active = first;

        late StateSetter updateParent;

        final List<int> states = [];

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateParent = setState;

                return _engine<int>(
                  source: (_) => active.watch,
                  callListenerOnInit: true,
                  listener: (_, state) => states.add(state),
                  child: const SizedBox(),
                );
              },
            ),
          ),
        );

        await tester.pump();

        expect(states, [1]);

        updateParent(() {
          active = second;
        });
        await tester.pump();

        // Replacing dependencies must not replay the initial callback.
        expect(states, [1]);

        second.state = 6;
        await tester.pump();

        expect(states, [1, 6]);

        await tester.pumpWidget(const SizedBox());
        first.dispose();
        second.dispose();
      },
    );

    testWidgets(
      'updates builder without repeating initial listener when multiple list dependencies are replaced at runtime',
      (tester) async {
        final TestSource<int> first = TestSource(1);
        final TestSource<int> second = TestSource(10);
        final TestSource<int> replacement = TestSource(5);

        List<TestSource<int>> activeFields = [first, second];

        late StateSetter updateParent;

        final List<List<int>> buildStates = [];
        final List<List<int>> listenerStates = [];

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateParent = setState;

                return _engine<List<int>>(
                  source: (_) => [
                    for (final TestSource<int> field in activeFields)
                      field.watch,
                  ],
                  callListenerOnInit: true,
                  builder: (_, state, _) {
                    buildStates.add(state);
                    return const SizedBox();
                  },
                  listener: (_, state) => listenerStates.add(state),
                );
              },
            ),
          ),
        );

        await tester.pump();

        expect(buildStates, [
          [1, 10],
        ]);
        expect(listenerStates, [
          [1, 10],
        ]);

        // Replace the first dependency while retaining the second.
        updateParent(() {
          activeFields = [replacement, second];
        });
        await tester.pump();

        expect(buildStates, [
          [1, 10],
          [5, 10],
        ]);
        expect(listenerStates, [
          [1, 10],
        ]);

        // The removed dependency must no longer trigger updates.
        first.state = 2;
        await tester.pump();

        expect(buildStates, [
          [1, 10],
          [5, 10],
        ]);
        expect(listenerStates, [
          [1, 10],
        ]);

        // The replacement dependency must trigger both callbacks.
        replacement.state = 6;
        await tester.pump();

        expect(buildStates.last, [6, 10]);
        expect(listenerStates.last, [6, 10]);

        // The retained dependency must continue triggering both callbacks.
        second.state = 11;
        await tester.pump();

        expect(buildStates.last, [6, 11]);
        expect(listenerStates.last, [6, 11]);

        await tester.pumpWidget(const SizedBox());

        first.dispose();
        second.dispose();
        replacement.dispose();
      },
    );
    testWidgets('initial listener receives the collected combined state', (
      tester,
    ) async {
      final TestSource<int> first = TestSource(5);
      final TestSource<int> second = TestSource(9);

      final List<List<int>> states = [];

      await tester.pumpWidget(
        _host(
          _engine<List<int>>(
            source: (_) => [first.watch, second.watch],
            callListenerOnInit: true,
            listener: (_, state) => states.add(state),
            child: const SizedBox(),
          ),
        ),
      );

      await tester.pump();

      expect(states, [
        [5, 9],
      ]);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    group('lifecycle and validation', () {
      testWidgets('removes subscriptions when the engine is disposed', (
        tester,
      ) async {
        final TestSource<int> field = TestSource(0);
        final List<int> states = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => field.watch,
              builder: (_, state, _) {
                states.add(state);
                return const SizedBox();
              },
            ),
          ),
        );

        expect(states, [0]);

        // The engine must have subscribed to the field.
        expect(field.hasSubscribers, isTrue);

        await tester.pumpWidget(const SizedBox());

        // The engine must remove its actual subscription on disposal.
        expect(field.hasSubscribers, isFalse);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      });

      testWidgets('asserts when no watched state source is collected', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: (_) => 0,
              builder: (_, state, _) => Text('$state'),
            ),
          ),
        );

        expect(tester.takeException(), isA<AssertionError>());
      });

      test(
        'watch throws an assertion when used outside a dependency collection',
        () {
          final TestSource<int> field = TestSource(0);

          expect(() => field.watch, throwsA(isA<AssertionError>()));

          field.dispose();
        },
      );
    });

    group('External package integration', () {
      testWidgets(
        'collects and synchronizes resolved and watched dependencies during initialization and dependency changes',
        (tester) async {
          const _ResolvedOwner firstOwner = _ResolvedOwner('owner', 1);
          const _ResolvedOwner secondOwner = _ResolvedOwner('owner', 2);
          const _ResolvedOwner thirdOwner = _ResolvedOwner(
            'replacement-owner',
            3,
          );

          _ResolvedOwner activeOwner = firstOwner;
          late StateSetter updateOwner;

          final TestSource<int> field = TestSource(10);
          final List<(int, int)> buildValues = [];

          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: StatefulBuilder(
                builder: (context, setState) {
                  updateOwner = setState;

                  return _ResolvedOwnerScope(
                    owner: activeOwner,
                    child: StateBuilder.combine(
                      source: (_) {
                        final _ResolvedOwner owner =
                            resolveTrackedDependency<_ResolvedOwner>(
                              key: activeOwner.key,
                              resolve: (context) {
                                return context
                                    .getInheritedWidgetOfExactType<
                                      _ResolvedOwnerScope
                                    >()!
                                    .owner;
                              },
                              registerDependency: (context, value, _) {
                                context
                                    .dependOnInheritedWidgetOfExactType<
                                      _ResolvedOwnerScope
                                    >();
                              },
                            );

                        return (
                          ownerValue: owner.value,
                          fieldValue: field.watch,
                        );
                      },
                      builder: (context, state, child) {
                        buildValues.add((state.ownerValue, state.fieldValue));

                        return Text('${state.ownerValue} ${state.fieldValue}');
                      },
                    ),
                  );
                },
              ),
            ),
          );

          // Initial collection and subscription synchronization.
          expect(find.text('1 10'), findsOneWidget);
          expect(field.hasSubscribers, isTrue);

          // Same dependency key, different resolved object identity.
          updateOwner(() {
            activeOwner = secondOwner;
          });
          await tester.pump();

          expect(find.text('2 10'), findsOneWidget);

          // Different key, but the resolved dependency count remains one.
          // Exercises the `next == null` branch in syncResolvedDependencies.
          updateOwner(() {
            activeOwner = thirdOwner;
          });
          await tester.pump();

          expect(find.text('3 10'), findsOneWidget);

          // Verify ordinary .watch subscriptions still work.
          field.state = 11;
          await tester.pump();

          expect(find.text('3 11'), findsOneWidget);

          expect(buildValues, [(1, 10), (2, 10), (3, 10), (3, 11)]);

          await tester.pumpWidget(const SizedBox());

          expect(field.hasSubscribers, isFalse);
          field.dispose();
        },
      );
    });
  });
}

class _CombinedState {
  const _CombinedState({required this.first, required this.second});

  final int first;
  final bool second;

  @override
  bool operator ==(Object other) {
    return other is _CombinedState &&
        other.first == first &&
        other.second == second;
  }

  @override
  int get hashCode => Object.hash(first, second);
}
