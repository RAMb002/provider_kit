import 'package:change_notifier_kit/change_notifier_kit.dart' show WatchBuilder;
import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart'
    show resolveMultiStateDependency;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

class _ResolvedValue {
  const _ResolvedValue(this.value);

  final String value;
}

void main() {
  group('Multi-state dependency integration', () {
    // =========================================================================
    // RESOLUTION OUTSIDE COLLECTION
    // =========================================================================

    test('throws when resolving outside a dependency collection', () {
      expect(
        () => resolveMultiStateDependency<_ResolvedValue>(
          key: 'outside',
          resolve: (_) => const _ResolvedValue('value'),
          registerDependency: (_, _) {},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('dependency-collecting callback'),
          ),
        ),
      );
    });

    // =========================================================================
    // DEPENDENCY RESOLUTION
    // =========================================================================

    testWidgets('resolves using the active BuildContext', (tester) async {
      const expected = _ResolvedValue('resolved');

      BuildContext? builderContext;
      BuildContext? resolveContext;
      _ResolvedValue? resolvedValue;

      await tester.pumpWidget(
        _host(
          WatchBuilder(
            builder: (context, child) {
              builderContext = context;

              resolvedValue = resolveMultiStateDependency<_ResolvedValue>(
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
        const expected = _ResolvedValue('registered');

        BuildContext? builderContext;
        BuildContext? registeredContext;
        _ResolvedValue? registeredValue;

        await tester.pumpWidget(
          _host(
            WatchBuilder(
              builder: (context, child) {
                builderContext = context;

                final value = resolveMultiStateDependency<_ResolvedValue>(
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
        const first = _ResolvedValue('first');
        const second = _ResolvedValue('second');

        final registrations = <_ResolvedValue>[];

        await tester.pumpWidget(
          _host(
            WatchBuilder(
              builder: (context, child) {
                final firstValue = resolveMultiStateDependency<_ResolvedValue>(
                  key: 'shared',
                  resolve: (_) => first,
                  registerDependency: (_, value) {
                    registrations.add(value);
                  },
                );

                final secondValue = resolveMultiStateDependency<_ResolvedValue>(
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
              resolveMultiStateDependency<_ResolvedValue>(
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
        () => resolveMultiStateDependency<_ResolvedValue>(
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
                resolveMultiStateDependency<_ResolvedValue>(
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
          () => resolveMultiStateDependency<_ResolvedValue>(
            key: 'outside',
            resolve: (_) => const _ResolvedValue('value'),
            registerDependency: (_, _) {},
          ),
          throwsA(isA<StateError>()),
        );

        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
