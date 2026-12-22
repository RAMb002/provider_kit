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
          registerDependency: (_, _) {},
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
                registerDependency: (_, _) {},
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
                      registerDependency: (context, value) {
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
                      registerDependency: (_, value) {
                        registrations.add(value);
                      },
                    );

                final _ResolvedValue secondValue =
                    resolveTrackedDependency<_ResolvedValue>(
                      key: 'shared',
                      resolve: (_) => second,
                      registerDependency: (_, value) {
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
                registerDependency: (_, _) {},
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
          registerDependency: (_, _) {},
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
                  registerDependency: (_, _) {},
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
            registerDependency: (_, _) {},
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
  });
}
