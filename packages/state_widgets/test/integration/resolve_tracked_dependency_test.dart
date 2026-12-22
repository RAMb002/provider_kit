import 'package:async_state/async_state.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets/src/integration/resolve_tracked_dependency.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_sources.dart';

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

class _ResolvedValue {
  const _ResolvedValue(this.value);

  final String value;
}

void main() {
  group('Tracked dependency integration', () {
    // =========================================================================
    // RESOLUTION OUTSIDE COLLECTION
    // =========================================================================

    test('throws when resolving outside a dependency collection', () {
      expect(
        () => resolveTrackedDependency<_ResolvedValue>(
          key: 'outside',
          resolve: (_) => const _ResolvedValue('value'),
          registerDependency: (_, _, _) {},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('can only be resolved inside the callback'),
          ),
        ),
      );
    });

    // =========================================================================
    // DEPENDENCY RESOLUTION
    // =========================================================================

    testWidgets('resolves using the active BuildContext', (tester) async {
      const _ResolvedValue expected = _ResolvedValue('resolved');

      BuildContext? builderContext;
      BuildContext? resolveContext;
      _ResolvedValue? resolvedValue;

      await tester.pumpWidget(
        _host(
          WatchBuilder(
            builder: (context, child) {
              builderContext = context;

              resolvedValue = resolveTrackedDependency<_ResolvedValue>(
                key: 'owner',
                resolve: (context) {
                  resolveContext = context;
                  return expected;
                },
                registerDependency: (_, _, _) {},
              );

              return Text(resolvedValue!.value);
            },
          ),
        ),
      );

      expect(resolvedValue, same(expected));
      expect(resolveContext, same(builderContext));
      expect(find.text('resolved'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    // =========================================================================
    // DEPENDENCY REGISTRATION
    // =========================================================================

    testWidgets(
      'registers the resolved dependency with the active BuildContext',
      (tester) async {
        const _ResolvedValue expected = _ResolvedValue('registered');

        BuildContext? builderContext;
        BuildContext? registeredContext;
        _ResolvedValue? registeredValue;

        await tester.pumpWidget(
          _host(
            WatchBuilder(
              builder: (context, child) {
                builderContext = context;

                final _ResolvedValue value =
                    resolveTrackedDependency<_ResolvedValue>(
                      key: 'owner',
                      resolve: (_) => expected,
                      registerDependency: (context, value, _) {
                        registeredContext = context;
                        registeredValue = value;
                      },
                    );

                return Text(value.value);
              },
            ),
          ),
        );

        expect(find.text('registered'), findsOneWidget);
        expect(registeredContext, same(builderContext));
        expect(registeredValue, same(expected));

        await tester.pumpWidget(const SizedBox());
      },
    );

    // =========================================================================
    // DUPLICATE KEYS
    // =========================================================================

    testWidgets(
      'replaces the previous registration when the same key is resolved again',
      (tester) async {
        const _ResolvedValue first = _ResolvedValue('first');
        const _ResolvedValue second = _ResolvedValue('second');

        final List<_ResolvedValue> registrations = [];

        await tester.pumpWidget(
          _host(
            WatchBuilder(
              builder: (context, child) {
                final _ResolvedValue firstValue =
                    resolveTrackedDependency<_ResolvedValue>(
                      key: 'shared',
                      resolve: (_) => first,
                      registerDependency: (_, value, _) {
                        registrations.add(value);
                      },
                    );

                final _ResolvedValue secondValue =
                    resolveTrackedDependency<_ResolvedValue>(
                      key: 'shared',
                      resolve: (_) => second,
                      registerDependency: (_, value, _) {
                        registrations.add(value);
                      },
                    );

                return Text('${firstValue.value} ${secondValue.value}');
              },
            ),
          ),
        );

        expect(find.text('first second'), findsOneWidget);

        // The last registration for the same key replaces the first.
        expect(registrations, [second]);

        await tester.pumpWidget(const SizedBox());
      },
    );

    // =========================================================================
    // COLLECTION SCOPE CLEANUP
    // =========================================================================

    testWidgets('cleans the collection scope when the resolver throws', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          WatchBuilder(
            builder: (context, child) {
              resolveTrackedDependency<_ResolvedValue>(
                key: 'owner',
                resolve: (_) {
                  throw StateError('Resolution failed');
                },
                registerDependency: (_, _, _) {},
              );

              return const SizedBox();
            },
          ),
        ),
      );

      expect(
        tester.takeException(),
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Resolution failed',
        ),
      );

      // The previous collection must not remain active.
      expect(
        () => resolveTrackedDependency<_ResolvedValue>(
          key: 'outside',
          resolve: (_) => const _ResolvedValue('value'),
          registerDependency: (_, _, _) {},
        ),
        throwsA(isA<StateError>()),
      );

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'cleans the collection scope when the builder callback throws',
      (tester) async {
        await tester.pumpWidget(
          _host(
            WatchBuilder(
              builder: (context, child) {
                resolveTrackedDependency<_ResolvedValue>(
                  key: 'owner',
                  resolve: (_) => const _ResolvedValue('resolved'),
                  registerDependency: (_, _, _) {},
                );

                throw StateError('Builder failed');
              },
            ),
          ),
        );

        expect(
          tester.takeException(),
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Builder failed',
          ),
        );

        // Collection scope must have been removed despite the exception.
        expect(
          () => resolveTrackedDependency<_ResolvedValue>(
            key: 'outside',
            resolve: (_) => const _ResolvedValue('value'),
            registerDependency: (_, _, _) {},
          ),
          throwsA(isA<StateError>()),
        );

        await tester.pumpWidget(const SizedBox());
      },
    );

    // =========================================================================
    // TRACKING CHECK
    // =========================================================================

    testWidgets('tells when a callback that tracks .watch is running', (
      tester,
    ) async {
      final CounterSource counter = CounterSource();
      final List<String> checks = [];

      await tester.pumpWidget(
        _host(
          Column(
            children: [
              WatchBuilder(
                builder: (context, child) {
                  checks.add('watch builder: $isTrackingDependencies');
                  return Text('${counter.watch}');
                },
              ),
              StateBuilder.combine(
                source: (context) {
                  checks.add('combine source: $isTrackingDependencies');
                  return counter.watch;
                },
                builder: (context, count, child) {
                  checks.add('combine builder: $isTrackingDependencies');
                  return Text('$count');
                },
              ),
              StateBuilder(
                source: (context) {
                  checks.add('source: $isTrackingDependencies');
                  return counter;
                },
                builder: (context, count, child) => Text('$count'),
              ),
            ],
          ),
        ),
      );

      expect(checks, [
        'watch builder: true',
        'combine source: true',
        'combine builder: false',
        'source: false',
      ]);
      expect(isTrackingDependencies, isFalse);

      checks.clear();
      counter.increment();
      await tester.pump();

      // The combine callback runs as soon as the source changes, the
      // builders while the frame builds.
      expect(checks, [
        'combine source: true',
        'watch builder: true',
        'combine builder: false',
      ]);

      await tester.pumpWidget(const SizedBox());
      counter.dispose();
    });

    // =========================================================================
    // TRACKING OF REGISTRATIONS
    // =========================================================================

    final List<({String name, Widget Function(Object? Function() read) build})>
    trackingWidgets = [
      (
        name: 'StateBuilder.combine',
        build: (read) => StateBuilder.combine(
          source: (context) => read(),
          builder: (context, value, child) => const SizedBox(),
        ),
      ),
      (
        name: 'WatchBuilder',
        build: (read) => WatchBuilder(
          builder: (context, child) {
            read();
            return const SizedBox();
          },
        ),
      ),
    ];

    for (final (:String name, :build) in trackingWidgets) {
      testWidgets(
        '$name tells each registration whether it still tracks its object',
        (tester) async {
          const _ResolvedValue first = _ResolvedValue('first');
          const _ResolvedValue second = _ResolvedValue('second');
          final CounterSource step = CounterSource();
          final CounterSource other = CounterSource();
          final List<({_ResolvedValue value, bool Function() isTracked})>
          registrations = [];

          _ResolvedValue resolve(_ResolvedValue value) {
            return resolveTrackedDependency<_ResolvedValue>(
              key: 'owner',
              resolve: (_) => value,
              registerDependency: (_, value, isTracked) {
                registrations.add((value: value, isTracked: isTracked));
              },
            );
          }

          List<bool> trackedOf(_ResolvedValue value) => [
            for (final registration in registrations)
              if (identical(registration.value, value))
                registration.isTracked(),
          ];

          await tester.pumpWidget(
            _host(
              build(() {
                final int value = other.watch;
                return switch (step.watch) {
                  0 => (resolve(first), value),
                  1 => (resolve(second), value),
                  _ => value,
                };
              }),
            ),
          );

          expect(trackedOf(first), [true]);

          // Reading the same object again keeps every registration of it.
          other.increment();
          await tester.pump();

          expect(trackedOf(first), [true, true]);

          // Reading a replacement drops the registrations of the first one.
          step.state = 1;
          await tester.pump();

          expect(trackedOf(first), [false, false]);
          expect(trackedOf(second), [true]);

          // No longer reading the key drops the second one too.
          step.state = 2;
          await tester.pump();

          expect(trackedOf(second), [false]);

          // Reading the first object again tracks it again.
          step.state = 0;
          await tester.pump();

          expect(trackedOf(first), [true, true, true]);
          expect(trackedOf(second), [false]);

          await tester.pumpWidget(const SizedBox());
          step.dispose();
          other.dispose();
        },
      );
    }

    // =========================================================================
    // REPLACEMENT WITHOUT A NOTIFICATION
    // =========================================================================

    testWidgets('StateBuilder.combine collects again before building when a '
        'dependency was replaced without notifying it', (tester) async {
      final _SourceOwner<int> first = _SourceOwner('first', TestSource(1));
      final _SourceOwner<int> second = _SourceOwner('second', TestSource(2));
      _SourceOwner<int> current = first;
      final CounterSource tick = CounterSource();
      int runs = 0;
      final List<String> built = [];

      await tester.pumpWidget(
        _host(
          StateBuilder.combine(
            source: (context) {
              runs++;
              final _SourceOwner<int> owner =
                  resolveTrackedDependency<_SourceOwner<int>>(
                    key: 'owner',
                    resolve: (_) => current,
                    registerDependency: (_, _, _) {},
                  );
              return '${owner.name} ${owner.source.watch} ${tick.watch}';
            },
            builder: (context, value, child) {
              built.add(value);
              return Text(value);
            },
          ),
        ),
      );

      // A change requests a rebuild, then the object is replaced before
      // the frame, without the widget being notified.
      tick.increment();
      current = second;
      await tester.pump();

      expect(runs, 3);
      expect(built, ['first 1 0', 'second 2 1']);
      expect(first.source.hasSubscribers, isFalse);
      expect(second.source.subscriberCount, 1);

      first.source.state = 10;
      await tester.pump();

      expect(runs, 3);

      second.source.state = 20;
      await tester.pump();

      expect(built, ['first 1 0', 'second 2 1', 'second 20 1']);

      await tester.pumpWidget(const SizedBox());

      expect(second.source.hasSubscribers, isFalse);

      tick.dispose();
      first.source.dispose();
      second.source.dispose();
    });

    testWidgets(
      'AsyncStateBuilder.combine collects again before building when a '
      'dependency was replaced without notifying it',
      (tester) async {
        final _SourceOwner<AsyncState<int>> first = _SourceOwner(
          'first',
          TestAsyncSource(const AsyncData(1)),
        );
        final _SourceOwner<AsyncState<int>> second = _SourceOwner(
          'second',
          TestAsyncSource(const AsyncData(2)),
        );
        _SourceOwner<AsyncState<int>> current = first;
        final TestAsyncSource<int> tick = TestAsyncSource(const AsyncData(0));
        int runs = 0;
        final List<String> built = [];

        await tester.pumpWidget(
          _host(
            AsyncStateBuilder.combine(
              source: (context) {
                runs++;
                final _SourceOwner<AsyncState<int>> owner =
                    resolveTrackedDependency<_SourceOwner<AsyncState<int>>>(
                      key: 'owner',
                      resolve: (_) => current,
                      registerDependency: (_, _, _) {},
                    );
                return (
                  name: owner.name,
                  value: owner.source.watch,
                  tick: tick.watch,
                );
              },
              dataBuilder: (context, state, child) {
                final String shown =
                    '${state.name} ${state.value.data} ${state.tick.data}';
                built.add(shown);
                return Text(shown);
              },
            ),
          ),
        );

        tick.emit(const AsyncData(1));
        current = second;
        await tester.pump();

        expect(runs, 3);
        expect(built, ['first 1 0', 'second 2 1']);
        expect(first.source.hasSubscribers, isFalse);
        expect(second.source.subscriberCount, 1);

        first.source.state = const AsyncData(10);
        await tester.pump();

        expect(runs, 3);

        second.source.state = const AsyncData(20);
        await tester.pump();

        expect(built, ['first 1 0', 'second 2 1', 'second 20 1']);

        await tester.pumpWidget(const SizedBox());

        expect(second.source.hasSubscribers, isFalse);

        tick.dispose();
        first.source.dispose();
        second.source.dispose();
      },
    );
  });
}

/// An object that an integration resolves, holding a source of its own.
class _SourceOwner<T> {
  _SourceOwner(this.name, this.source);

  final String name;

  final TestSource<T> source;
}
