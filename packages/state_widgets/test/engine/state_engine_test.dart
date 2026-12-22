// ignore_for_file: invalid_use_of_protected_member

import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets/src/engine/state_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_sources.dart';

StateEngine<T> _engine<T>({
  required StateSource<T> source,
  StateWidgetBuilder<T>? builder,
  StateWidgetListener<T>? listener,
  ListenWhen<T>? listenWhen,
  BuildWhen<T>? buildWhen,
  bool callListenerOnInit = false,
  Widget? child,
}) {
  return StateEngine<T>(
    source: source,
    builder: builder,
    listener: listener,
    listenWhen: listenWhen,
    buildWhen: buildWhen,
    callListenerOnInit: callListenerOnInit,
    widgetName: 'StateEngine',
    child: child,
  );
}

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

class _TestSource<T> implements StateSource<T> {
  _TestSource(this._state);

  T _state;
  final List<StateSourceListener<T>> _listeners = [];

  @override
  T get state => _state;

  int get listenerCount => _listeners.length;

  void emit(T value) {
    _state = value;
    notify();
  }

  void notify() {
    for (final StateSourceListener<T> listener
        in List<StateSourceListener<T>>.of(_listeners)) {
      listener(_state);
    }
  }

  @override
  StateSubscription subscribe(StateSourceListener<T> listener) {
    _listeners.add(listener);

    return StateSubscription(() => _listeners.remove(listener));
  }
}

class _NotifyDuringInit extends StatefulWidget {
  const _NotifyDuringInit({required this.onInit, required this.child});

  final VoidCallback onInit;
  final Widget child;

  @override
  State<_NotifyDuringInit> createState() => _NotifyDuringInitState();
}

class _NotifyDuringInitState extends State<_NotifyDuringInit> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _EquatableValue {
  const _EquatableValue(this.value);

  final int value;

  @override
  bool operator ==(Object other) =>
      other is _EquatableValue && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

void main() {
  group('StateEngine', () {
    group('direct source', () {
      testWidgets('reads the initial state and subscribes once', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(5);
        final List<int> states = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, _) {
                states.add(state);
                return Text('$state');
              },
            ),
          ),
        );

        expect(states, [5]);
        expect(find.text('5'), findsOneWidget);
        expect(source.listenerCount, 1);

        await tester.pumpWidget(const SizedBox());
        expect(source.listenerCount, 0);
      });

      testWidgets('updates the builder and listener when state changes', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> buildStates = [];
        final List<int> listenerStates = [];
        final List<(int, int)> listenTransitions = [];
        final List<(int, int)> rebuildTransitions = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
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
                return Text('$state');
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        for (int value = 1; value <= 4; value++) {
          source.emit(value);
          await tester.pump();
        }

        expect(buildStates, [0, 1, 2, 3, 4]);
        expect(listenerStates, [1, 2, 3, 4]);
        expect(find.text('4'), findsOneWidget);

        expect(listenTransitions, [(0, 1), (1, 2), (2, 3), (3, 4)]);

        expect(rebuildTransitions, [(0, 1), (1, 2), (2, 3), (3, 4)]);
      });

      testWidgets('ignores notifications when the state is unchanged', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(7);
        int buildCount = 0;
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, _) {
                buildCount++;
                return Text('$state');
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        source.notify();
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerStates, isEmpty);
      });

      testWidgets('rebinds when the direct source is replaced', (tester) async {
        final _TestSource<int> first = _TestSource(1);
        final _TestSource<int> second = _TestSource(10);
        final List<int> buildStates = [];
        final List<int> listenerStates = [];
        _TestSource<int> active = first;
        late StateSetter rebuild;

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                rebuild = setState;
                return _engine<int>(
                  source: active,
                  builder: (_, state, _) {
                    buildStates.add(state);
                    return Text('$state');
                  },
                  listener: (_, state) => listenerStates.add(state),
                );
              },
            ),
          ),
        );

        first.emit(2);
        await tester.pump();
        expect(listenerStates, [2]);

        rebuild(() => active = second);
        await tester.pump();

        expect(buildStates, [1, 2, 10]);
        expect(listenerStates, [2]);
        expect(first.listenerCount, 0);
        expect(second.listenerCount, 1);

        first.emit(3);
        await tester.pump();
        expect(listenerStates, [2]);

        second.emit(11);
        await tester.pump();
        expect(listenerStates, [2, 11]);
        expect(find.text('11'), findsOneWidget);
      });

      testWidgets(
        'maintains a single source subscription across parent rebuilds',
        (tester) async {
          final _TestSource<int> source = _TestSource(0);
          final List<int> listenerStates = [];
          int parentBuildCount = 0;
          late StateSetter rebuild;

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  rebuild = setState;
                  parentBuildCount++;
                  return _engine<int>(
                    source: source,
                    listener: (_, state) => listenerStates.add(state),
                    child: const SizedBox(),
                  );
                },
              ),
            ),
          );

          expect(source.listenerCount, 1);

          rebuild(() {});
          await tester.pump();
          rebuild(() {});
          await tester.pump();

          expect(parentBuildCount, 3);
          expect(source.listenerCount, 1);

          source.emit(1);
          await tester.pump();
          expect(listenerStates, [1]);
        },
      );

      testWidgets('preserves the child in listener-only mode', (tester) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              listener: (_, state) => listenerStates.add(state),
              child: const Text('Preserved child'),
            ),
          ),
        );

        source.emit(1);
        await tester.pump();

        expect(find.text('Preserved child'), findsOneWidget);
        expect(listenerStates, [1]);
      });
    });

    group('builder and listener behavior', () {
      testWidgets('applies listenWhen and buildWhen independently', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> buildStates = [];
        final List<int> listenerStates = [];
        final List<(int, int)> listenTransitions = [];
        final List<(int, int)> rebuildTransitions = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              listenWhen: (previous, current) {
                listenTransitions.add((previous, current));
                return (previous + current) % 3 == 0;
              },
              buildWhen: (previous, current) {
                rebuildTransitions.add((previous, current));
                return current.isOdd;
              },
              builder: (_, state, _) {
                buildStates.add(state);
                return Text('$state');
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        source.emit(1);
        await tester.pump();

        source.emit(2);
        await tester.pump();

        source.emit(3);
        await tester.pump();

        expect(buildStates, [0, 1, 3]);
        expect(listenerStates, [2]);

        expect(listenTransitions, [(0, 1), (1, 2), (2, 3)]);

        expect(rebuildTransitions, [(0, 1), (1, 2), (2, 3)]);
      });

      testWidgets(
        'preserves the last accepted state when parent rebuilds after a filtered update',
        (tester) async {
          final _TestSource<int> source = _TestSource(0);
          final List<int> buildStates = [];
          late StateSetter rebuildParent;

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  rebuildParent = setState;

                  return _engine<int>(
                    source: source,
                    buildWhen: (_, current) => current.isEven,
                    builder: (_, state, _) {
                      buildStates.add(state);
                      return Text('$state');
                    },
                  );
                },
              ),
            ),
          );

          expect(buildStates, [0]);

          source.emit(1);
          source.emit(2);
          source.emit(3);
          await tester.pump();

          expect(buildStates, [0, 2]);

          rebuildParent(() {});
          await tester.pump();

          expect(buildStates, [0, 2, 2]);
          expect(find.text('2'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
        },
      );
      testWidgets('advances the previous-state baseline when filtered', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> previousStates = [];
        final List<int> currentStates = [];
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              listenWhen: (previous, current) {
                previousStates.add(previous);
                currentStates.add(current);
                return current % 3 == 0;
              },
              listener: (_, state) => listenerStates.add(state),
              child: const SizedBox(),
            ),
          ),
        );

        source.emit(1);
        source.emit(2);
        source.emit(3);
        source.emit(4);
        source.emit(5);

        expect(previousStates, [0, 1, 2, 3, 4]);
        expect(currentStates, [1, 2, 3, 4, 5]);
        expect(listenerStates, [3]);
      });

      testWidgets('forwards listenWhen for normal state notifications', (
        tester,
      ) async {
        final CounterSource source = CounterSource();
        final List<int> states = [];
        final List<int> previousStates = [];
        final List<int> currentStates = [];

        await tester.pumpWidget(
          StateListener<int>(
            source: (_) => source,
            listenWhen: (previous, current) {
              previousStates.add(previous);
              currentStates.add(current);

              return current.isEven;
            },
            listener: (_, state) => states.add(state),
            child: const SizedBox(),
          ),
        );

        source.increment();
        await tester.pump();

        expect(states, isEmpty);

        source.increment();
        await tester.pump();

        expect(states, [2]);
        expect(previousStates, [0, 1]);
        expect(currentStates, [1, 2]);
      });

      testWidgets('delivers every listener event but batches rebuilds', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> buildStates = [];
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, _) {
                buildStates.add(state);
                return Text('$state');
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        source.emit(1);
        source.emit(2);

        expect(listenerStates, [1, 2]);
        await tester.pump();

        expect(buildStates, [0, 2]);
        expect(find.text('2'), findsOneWidget);
      });

      testWidgets('passes the supplied child to the builder', (tester) async {
        final _TestSource<int> source = _TestSource(3);
        const Text child = Text('Builder child');
        Widget? receivedChild;

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, child) {
                receivedChild = child;
                return Column(children: [Text('$state'), ?child]);
              },
              child: child,
            ),
          ),
        );

        expect(identical(receivedChild, child), isTrue);
        expect(find.text('Builder child'), findsOneWidget);
      });
    });

    group('widget configuration updates', () {
      testWidgets('uses updated callbacks without resubscribing', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> firstBuildStates = [];
        final List<int> secondBuildStates = [];
        final List<int> firstListenerStates = [];
        final List<int> secondListenerStates = [];
        final List<(int, int)> firstListenTransitions = [];
        final List<(int, int)> secondListenTransitions = [];
        final List<(int, int)> firstRebuildTransitions = [];
        final List<(int, int)> secondRebuildTransitions = [];

        bool useUpdatedCallbacks = false;
        late StateSetter updateConfiguration;

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateConfiguration = setState;
                final bool useUpdated = useUpdatedCallbacks;

                return _engine<int>(
                  source: source,
                  listenWhen: (previous, current) {
                    (useUpdated
                            ? secondListenTransitions
                            : firstListenTransitions)
                        .add((previous, current));
                    return useUpdated;
                  },
                  buildWhen: (previous, current) {
                    (useUpdated
                            ? secondRebuildTransitions
                            : firstRebuildTransitions)
                        .add((previous, current));
                    return useUpdated;
                  },
                  builder: (_, state, _) {
                    (useUpdated ? secondBuildStates : firstBuildStates).add(
                      state,
                    );
                    return Text('$state');
                  },
                  listener: (_, state) {
                    (useUpdated ? secondListenerStates : firstListenerStates)
                        .add(state);
                  },
                );
              },
            ),
          ),
        );

        expect(firstBuildStates, [0]);
        expect(source.listenerCount, 1);

        updateConfiguration(() => useUpdatedCallbacks = true);
        await tester.pump();

        expect(firstListenerStates, isEmpty);
        expect(secondBuildStates, [0]);
        expect(source.listenerCount, 1);

        source.emit(1);
        await tester.pump();

        expect(firstListenTransitions, isEmpty);
        expect(firstRebuildTransitions, isEmpty);
        expect(firstListenerStates, isEmpty);
        expect(secondListenTransitions, [(0, 1)]);
        expect(secondRebuildTransitions, [(0, 1)]);
        expect(secondListenerStates, [1]);
        expect(secondBuildStates, [0, 1]);
        expect(source.listenerCount, 1);

        await tester.pumpWidget(const SizedBox());
        expect(source.listenerCount, 0);
      });

      testWidgets('uses the current source state when a builder is added', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> buildStates = [];

        bool showBuilder = false;
        late StateSetter updateConfiguration;

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateConfiguration = setState;

                return _engine<int>(
                  source: source,
                  builder: showBuilder
                      ? (_, state, _) {
                          buildStates.add(state);
                          return Text('$state');
                        }
                      : null,
                  child: const Text('Listener only'),
                );
              },
            ),
          ),
        );

        expect(find.text('Listener only'), findsOneWidget);

        // Update the source while no builder is configured.
        source.emit(42);

        // Add a builder to the existing StateEngine.
        updateConfiguration(() => showBuilder = true);
        await tester.pump();

        expect(buildStates, [42]);
        expect(find.text('42'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      });

      testWidgets(
        'does not replay the initial callback when callListenerOnInit is enabled later',
        (tester) async {
          final _TestSource<int> source = _TestSource(0);
          final List<int> firstListenerStates = [];
          final List<int> secondListenerStates = [];
          bool enableInitialListener = false;
          late StateSetter updateConfiguration;

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  updateConfiguration = setState;
                  final bool enabled = enableInitialListener;

                  return _engine<int>(
                    source: source,
                    callListenerOnInit: enabled,
                    listener: (_, state) {
                      (enabled ? secondListenerStates : firstListenerStates)
                          .add(state);
                    },
                    child: const SizedBox(),
                  );
                },
              ),
            ),
          );

          await tester.pump();
          expect(firstListenerStates, isEmpty);
          expect(secondListenerStates, isEmpty);

          updateConfiguration(() => enableInitialListener = true);
          await tester.pump();

          // Enabling the option after initialization must not replay the
          // initial state as though the engine had just mounted.
          expect(secondListenerStates, isEmpty);

          source.emit(1);
          expect(firstListenerStates, isEmpty);
          expect(secondListenerStates, [1]);

          await tester.pumpWidget(const SizedBox());
          expect(source.listenerCount, 0);
        },
      );
    });

    group('reentrant notifications', () {
      testWidgets(
        'processes a state change triggered from a normal listener in order',
        (tester) async {
          final _TestSource<int> source = _TestSource(0);
          final List<int> buildStates = [];
          final List<int> listenerStates = [];
          final List<(int, int)> transitions = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: source,
                listenWhen: (previous, current) {
                  transitions.add((previous, current));
                  return true;
                },
                builder: (_, state, _) {
                  buildStates.add(state);
                  return Text('$state');
                },
                listener: (_, state) {
                  listenerStates.add(state);
                  if (state == 1) {
                    source.emit(2);
                  }
                },
              ),
            ),
          );

          source.emit(1);

          // Listener delivery is synchronous, including the reentrant event.
          expect(listenerStates, [1, 2]);
          expect(transitions, [(0, 1), (1, 2)]);

          await tester.pump();

          // Both notifications are coalesced into one builder update.
          expect(buildStates, [0, 2]);
          expect(find.text('2'), findsOneWidget);
        },
      );
    });

    group('state equality', () {
      testWidgets('uses value equality when deciding whether to notify', (
        tester,
      ) async {
        final _TestSource<_EquatableValue> source = _TestSource(
          const _EquatableValue(1),
        );
        final List<_EquatableValue> buildStates = [];
        final List<_EquatableValue> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<_EquatableValue>(
              source: source,
              builder: (_, state, _) {
                buildStates.add(state);
                return Text('${state.value}');
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        // A distinct instance with an equal value is not a state change.
        source.emit(const _EquatableValue(1));
        await tester.pump();

        expect(buildStates, [const _EquatableValue(1)]);
        expect(listenerStates, isEmpty);

        source.emit(const _EquatableValue(2));
        await tester.pump();

        expect(buildStates, [
          const _EquatableValue(1),
          const _EquatableValue(2),
        ]);
        expect(listenerStates, [const _EquatableValue(2)]);
        expect(find.text('2'), findsOneWidget);
      });
    });

    group('initial listener', () {
      testWidgets('does not invoke the initial listener by default', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(5);
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              listener: (_, state) => listenerStates.add(state),
              child: const SizedBox(),
            ),
          ),
        );
        await tester.pump();

        expect(listenerStates, isEmpty);
      });

      testWidgets('invokes the initial listener when requested', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(5);
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              callListenerOnInit: true,
              listener: (_, state) => listenerStates.add(state),
              child: const SizedBox(),
            ),
          ),
        );
        await tester.pump();

        expect(listenerStates, [5]);
      });

      testWidgets('delivers the initial callback before queued changes', (
        tester,
      ) async {
        final TestSource<int> source = TestSource(0);
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              callListenerOnInit: true,
              listener: (_, state) => listenerStates.add(state),
              child: _NotifyDuringInit(
                onInit: () {
                  source.state = 1;
                  source.state = 2;
                  source.state = 3;
                },
                child: const SizedBox(),
              ),
            ),
          ),
        );

        expect(listenerStates, [0, 1, 2, 3]);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets('filters queued listener notifications with listenWhen', (
        tester,
      ) async {
        final TestSource<int> source = TestSource(0);
        final List<int> listenerStates = [];
        final List<int> previousStates = [];
        final List<int> currentStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              callListenerOnInit: true,
              buildWhen: (_, _) => false,
              listenWhen: (previous, current) {
                previousStates.add(previous);
                currentStates.add(current);
                return current.isEven;
              },
              listener: (_, state) => listenerStates.add(state),
              child: _NotifyDuringInit(
                onInit: () {
                  source
                    ..state = 1
                    ..state = 2
                    ..state = 3;
                },
                child: const SizedBox(),
              ),
            ),
          ),
        );

        expect(listenerStates, [0, 2]);
        expect(previousStates, [0, 1, 2]);
        expect(currentStates, [1, 2, 3]);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets('clears queued changes when the initial listener throws', (
        tester,
      ) async {
        final TestSource<int> source = TestSource(0);
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              callListenerOnInit: true,
              listener: (_, state) {
                if (state == 0) {
                  throw StateError('initial callback failed');
                }
                listenerStates.add(state);
              },
              child: _NotifyDuringInit(
                onInit: () {
                  source.state = 1;
                  source.state = 2;
                },
                child: const SizedBox(),
              ),
            ),
          ),
        );

        final Object? exception = tester.takeException();
        expect(exception, isA<StateError>());

        source.state = 3;
        await tester.pump();

        expect(listenerStates, [3]);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets(
        'clears remaining queued changes when a queued listener throws',
        (tester) async {
          final TestSource<int> source = TestSource(0);
          final List<int> listenerStates = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: source,
                callListenerOnInit: true,
                listener: (_, state) {
                  if (state == 1) {
                    throw StateError('queued callback failed');
                  }
                  listenerStates.add(state);
                },
                child: _NotifyDuringInit(
                  onInit: () {
                    source.state = 1;
                    source.state = 2;
                  },
                  child: const SizedBox(),
                ),
              ),
            ),
          );

          expect(tester.takeException(), isA<StateError>());

          source.state = 3;
          await tester.pump();

          expect(listenerStates, [0, 3]);

          await tester.pumpWidget(const SizedBox());
          source.dispose();
        },
      );

      testWidgets('queues state changes triggered by the initial listener', (
        tester,
      ) async {
        final TestSource<int> source = TestSource(0);
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              callListenerOnInit: true,
              listener: (_, state) {
                listenerStates.add(state);
                if (state == 0) source.state = 1;
              },
              child: const SizedBox(),
            ),
          ),
        );
        await tester.pump();

        expect(listenerStates, [0, 1]);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });
    });

    group('rebuild scheduling', () {
      testWidgets('defers a rebuild triggered during the initial build', (
        tester,
      ) async {
        final TestSource<int> source = TestSource(0);
        final List<int> states = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, child) {
                states.add(state);
                return Column(children: [Text('$state'), child!]);
              },
              child: _NotifyDuringInit(
                onInit: () => source.state = 1,
                child: const SizedBox(),
              ),
            ),
          ),
        );

        expect(states, [0]);

        await tester.pump();

        expect(states, [0, 1]);
        expect(find.text('1'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });
      testWidgets('defers a rebuild requested while the builder is running', (
        tester,
      ) async {
        final TestSource<int> source = TestSource(0);
        int buildCount = 0;

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, _) {
                buildCount++;
                if (buildCount == 2) source.state = 2;
                return Text('$state');
              },
            ),
          ),
        );

        source.state = 1;
        await tester.pump();

        expect(buildCount, 2);
        expect(tester.takeException(), isNull);

        await tester.pump();

        expect(buildCount, 3);
        expect(find.text('2'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });

      testWidgets('coalesces multiple rebuild requests during one build', (
        tester,
      ) async {
        final TestSource<int> source = TestSource(0);
        final List<int> buildStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, _) {
                buildStates.add(state);
                if (state == 1) {
                  source.state = 2;
                  source.state = 3;
                }
                return Text('$state');
              },
            ),
          ),
        );

        source.state = 1;
        await tester.pump();

        expect(buildStates, [0, 1]);
        expect(tester.takeException(), isNull);

        await tester.pump();

        expect(buildStates, [0, 1, 3]);
        expect(find.text('3'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });
    });

    group('lifecycle', () {
      testWidgets('does not run a queued rebuild after disposal', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> buildStates = [];
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, _) {
                buildStates.add(state);
                return Text('$state');
              },
              listener: (_, state) => listenerStates.add(state),
            ),
          ),
        );

        // This schedules the engine's rebuild, but the widget is removed
        // before the next frame can perform it.
        source.emit(1);
        expect(listenerStates, [1]);
        expect(buildStates, [0]);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();

        // Notifications after disposal must not reach either callback.
        source.emit(2);
        await tester.pump();

        expect(buildStates, [0]);
        expect(listenerStates, [1]);
        expect(source.listenerCount, 0);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'does not run a deferred rebuild triggered during initial build after disposal',
        (tester) async {
          final TestSource<int> source = TestSource(0);
          final List<int> states = [];

          await tester.pumpWidget(
            _host(
              _engine<int>(
                source: source,
                builder: (_, state, child) {
                  states.add(state);
                  return Column(children: [Text('$state'), child!]);
                },
                child: _NotifyDuringInit(
                  onInit: () => source.state = 1,
                  child: const SizedBox(),
                ),
              ),
            ),
          );

          expect(states, [0]);

          // Dispose before the deferred rebuild executes.
          await tester.pumpWidget(const SizedBox());
          await tester.pump();

          expect(states, [0]);
          expect(tester.takeException(), isNull);

          source.dispose();
        },
      );

      testWidgets('removes the direct source subscription on disposal', (
        tester,
      ) async {
        final _TestSource<int> source = _TestSource(0);
        final List<int> buildStates = [];

        await tester.pumpWidget(
          _host(
            _engine<int>(
              source: source,
              builder: (_, state, _) {
                buildStates.add(state);
                return const SizedBox();
              },
            ),
          ),
        );

        expect(source.listenerCount, 1);
        await tester.pumpWidget(const SizedBox());
        expect(source.listenerCount, 0);

        source.emit(1);
        await tester.pump();
        expect(buildStates, [0]);
      });
    });
  });
}
