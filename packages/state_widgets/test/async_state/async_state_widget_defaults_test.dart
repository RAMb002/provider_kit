import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';
import '../helpers/test_widgets.dart';

// -----------------------------------------------------------------------------
// Dummy builders (defined once at top-level for reference equality tests)
// -----------------------------------------------------------------------------

Widget dummyInitialBuilder(BuildContext context, bool isSliver) =>
    const SizedBox(key: Key('initial'));

Widget dummyLoadingBuilder(
  BuildContext context,
  LoadingStateDetails details,
  bool isSliver,
) => const SizedBox(key: Key('loading'));

Widget dummyEmptyBuilder(BuildContext context, bool isSliver) =>
    const SizedBox(key: Key('empty'));

Widget dummyErrorBuilder(
  BuildContext context,
  ErrorStateDetails details,
  bool isSliver,
) => const SizedBox(key: Key('error'));

String? dummyMessageResolver(BuildContext context, String message) =>
    'dummy:$message';

// Alternative builders for override testing
Widget customInitialBuilder(BuildContext context, bool isSliver) =>
    const SizedBox(key: Key('custom_initial'));

Widget customLoadingBuilder(
  BuildContext context,
  LoadingStateDetails details,
  bool isSliver,
) => const SizedBox(key: Key('custom_loading'));

Widget customEmptyBuilder(BuildContext context, bool isSliver) =>
    const SizedBox(key: Key('custom_empty'));

Widget customErrorBuilder(
  BuildContext context,
  ErrorStateDetails details,
  bool isSliver,
) => const SizedBox(key: Key('custom_error'));

String? customMessageResolver(BuildContext context, String message) =>
    'custom:$message';

String? unhandledMessageResolver(BuildContext context, String message) => null;

String? emptyStringMessageResolver(BuildContext context, String message) => '';
// -----------------------------------------------------------------------------
// Test Suite
// -----------------------------------------------------------------------------

void main() {
  group('AsyncStateWidgetDefaults', () {
    // -------------------------------------------------------------------------
    // 1. Stores builders correctly
    // -------------------------------------------------------------------------
    testWidgets('stores all builders provided in standard constructor', (
      tester,
    ) async {
      const Key key = Key('defaults');
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            key: key,
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            messageResolver: dummyMessageResolver,
            child: SizedBox(),
          ),
        ),
      );

      final AsyncStateWidgetDefaults defaults = tester
          .widget<AsyncStateWidgetDefaults>(find.byKey(key));

      expect(defaults.initialBuilder, equals(dummyInitialBuilder));
      expect(defaults.loadingBuilder, equals(dummyLoadingBuilder));
      expect(defaults.emptyBuilder, equals(dummyEmptyBuilder));
      expect(defaults.errorBuilder, equals(dummyErrorBuilder));
      expect(defaults.messageResolver, equals(dummyMessageResolver));
    });

    // -------------------------------------------------------------------------
    // 2. maybeOf behavior
    // -------------------------------------------------------------------------
    testWidgets('maybeOf returns the defaults when present in tree', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            child: Builder(
              builder: (context) {
                final AsyncStateWidgetDefaults? result =
                    AsyncStateWidgetDefaults.maybeOf(context);
                expect(result, isNotNull);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
    });

    testWidgets('maybeOf returns null when defaults is missing from tree', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              final AsyncStateWidgetDefaults? result =
                  AsyncStateWidgetDefaults.maybeOf(context);
              expect(result, isNull);
              return const SizedBox();
            },
          ),
        ),
      );
    });

    // -------------------------------------------------------------------------
    // 3. of behavior
    // -------------------------------------------------------------------------
    testWidgets('of returns the defaults when present in tree', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            child: Builder(
              builder: (context) {
                final AsyncStateWidgetDefaults result =
                    AsyncStateWidgetDefaults.of(context);
                expect(result, isNotNull);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
    });

    testWidgets('of throws AssertionError when defaults is missing from tree', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              expect(
                () => AsyncStateWidgetDefaults.of(context),
                throwsAssertionError,
              );
              return const SizedBox();
            },
          ),
        ),
      );
    });

    // -------------------------------------------------------------------------
    // 4. updateShouldNotify behavior
    // -------------------------------------------------------------------------
    test(
      'updateShouldNotify returns false when all builders remain identical',
      () {
        const AsyncStateWidgetDefaults defaults1 = AsyncStateWidgetDefaults(
          initialBuilder: dummyInitialBuilder,
          loadingBuilder: dummyLoadingBuilder,
          emptyBuilder: dummyEmptyBuilder,
          errorBuilder: dummyErrorBuilder,
          child: SizedBox(),
        );

        const AsyncStateWidgetDefaults defaults2 = AsyncStateWidgetDefaults(
          initialBuilder: dummyInitialBuilder,
          loadingBuilder: dummyLoadingBuilder,
          emptyBuilder: dummyEmptyBuilder,
          errorBuilder: dummyErrorBuilder,
          child: SizedBox(),
        );

        expect(defaults2.updateShouldNotify(defaults1), isFalse);
      },
    );

    test('updateShouldNotify returns true when ANY builder changes', () {
      const AsyncStateWidgetDefaults base = AsyncStateWidgetDefaults(
        initialBuilder: dummyInitialBuilder,
        loadingBuilder: dummyLoadingBuilder,
        emptyBuilder: dummyEmptyBuilder,
        errorBuilder: dummyErrorBuilder,
        child: SizedBox(),
      );

      const AsyncStateWidgetDefaults changedInitial = AsyncStateWidgetDefaults(
        initialBuilder: customInitialBuilder,
        loadingBuilder: dummyLoadingBuilder,
        emptyBuilder: dummyEmptyBuilder,
        errorBuilder: dummyErrorBuilder,
        child: SizedBox(),
      );

      const AsyncStateWidgetDefaults changedLoading = AsyncStateWidgetDefaults(
        initialBuilder: dummyInitialBuilder,
        loadingBuilder: customLoadingBuilder,
        emptyBuilder: dummyEmptyBuilder,
        errorBuilder: dummyErrorBuilder,
        child: SizedBox(),
      );

      const AsyncStateWidgetDefaults changedEmpty = AsyncStateWidgetDefaults(
        initialBuilder: dummyInitialBuilder,
        loadingBuilder: dummyLoadingBuilder,
        emptyBuilder: customEmptyBuilder,
        errorBuilder: dummyErrorBuilder,
        child: SizedBox(),
      );

      const AsyncStateWidgetDefaults changedError = AsyncStateWidgetDefaults(
        initialBuilder: dummyInitialBuilder,
        loadingBuilder: dummyLoadingBuilder,
        emptyBuilder: dummyEmptyBuilder,
        errorBuilder: customErrorBuilder,
        child: SizedBox(),
      );

      expect(changedEmpty.updateShouldNotify(base), isTrue);
      expect(changedError.updateShouldNotify(base), isTrue);

      expect(changedInitial.updateShouldNotify(base), isTrue);
      expect(changedLoading.updateShouldNotify(base), isTrue);
    });

    // -------------------------------------------------------------------------
    // 5. AsyncStateWidgetDefaults.override Subtree Scoping Tests
    // -------------------------------------------------------------------------
    testWidgets(
      'override selectively updates specified builders while inheriting unpassed ones',
      (tester) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateWidgetDefaults(
              initialBuilder: dummyInitialBuilder,
              loadingBuilder: dummyLoadingBuilder,
              emptyBuilder: dummyEmptyBuilder,
              errorBuilder: dummyErrorBuilder,
              child: Builder(
                builder: (context) {
                  return AsyncStateWidgetDefaults.override(
                    context: context,
                    loadingBuilder:
                        customLoadingBuilder, // Override ONLY loading
                    child: Builder(
                      builder: (nestedContext) {
                        final AsyncStateWidgetDefaults defaults =
                            AsyncStateWidgetDefaults.of(nestedContext);

                        // Inherited from the root defaults
                        expect(
                          defaults.initialBuilder,
                          equals(dummyInitialBuilder),
                        );
                        expect(
                          defaults.emptyBuilder,
                          equals(dummyEmptyBuilder),
                        );
                        expect(
                          defaults.errorBuilder,
                          equals(dummyErrorBuilder),
                        );

                        // Overridden for this subtree
                        expect(
                          defaults.loadingBuilder,
                          equals(customLoadingBuilder),
                        );

                        return const SizedBox();
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    testWidgets(
      'override leaves parent defaults untouched outside the subtree',
      (tester) async {
        late BuildContext parentScopeContext;
        late BuildContext childScopeContext;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateWidgetDefaults(
              initialBuilder: dummyInitialBuilder,
              loadingBuilder: dummyLoadingBuilder,
              emptyBuilder: dummyEmptyBuilder,
              errorBuilder: dummyErrorBuilder,
              child: Builder(
                builder: (context) {
                  parentScopeContext = context;
                  return AsyncStateWidgetDefaults.override(
                    context: context,
                    initialBuilder: customInitialBuilder,
                    child: Builder(
                      builder: (nestedContext) {
                        childScopeContext = nestedContext;
                        return const SizedBox();
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );

        // Child subtree gets custom overridden builder
        expect(
          AsyncStateWidgetDefaults.of(childScopeContext).initialBuilder,
          equals(customInitialBuilder),
        );

        // Parent scope outside subtree retains base builder
        expect(
          AsyncStateWidgetDefaults.of(parentScopeContext).initialBuilder,
          equals(dummyInitialBuilder),
        );
      },
    );

    // -------------------------------------------------------------------------
    // 6. Optional builders and scopes without an ancestor
    // -------------------------------------------------------------------------
    testWidgets('builders and resolver are optional', (tester) async {
      AsyncStateWidgetDefaults? defaults;

      await tester.pumpWidget(
        AsyncStateWidgetDefaults(
          child: Builder(
            builder: (context) {
              defaults = AsyncStateWidgetDefaults.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(defaults, isNotNull);
      expect(defaults!.initialBuilder, isNull);
      expect(defaults!.loadingBuilder, isNull);
      expect(defaults!.emptyBuilder, isNull);
      expect(defaults!.errorBuilder, isNull);
      expect(defaults!.messageResolver, isNull);
    });

    testWidgets('override without an ancestor starts a new scope', (
      tester,
    ) async {
      AsyncStateWidgetDefaults? defaults;
      String? resolvedMessage;

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            return AsyncStateWidgetDefaults.override(
              context: context,
              loadingBuilder: customLoadingBuilder,
              messageResolver: customMessageResolver,
              child: Builder(
                builder: (nestedContext) {
                  defaults = AsyncStateWidgetDefaults.of(nestedContext);
                  resolvedMessage = nestedContext.resolveMessage('title');
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      );

      expect(defaults!.loadingBuilder, equals(customLoadingBuilder));
      expect(defaults!.initialBuilder, isNull);
      expect(defaults!.emptyBuilder, isNull);
      expect(defaults!.errorBuilder, isNull);
      expect(defaults!.messageResolver, equals(customMessageResolver));
      expect(resolvedMessage, 'custom:title');
    });

    // -------------------------------------------------------------------------
    // 6b. Context getters
    // -------------------------------------------------------------------------
    testWidgets('context getters return the builders of the defaults', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            child: Builder(
              builder: (context) {
                expect(context.initialStateWidget, equals(dummyInitialBuilder));
                expect(context.loadingStateWidget, equals(dummyLoadingBuilder));
                expect(context.emptyStateWidget, equals(dummyEmptyBuilder));
                expect(context.errorStateWidget, equals(dummyErrorBuilder));
                return const SizedBox();
              },
            ),
          ),
        ),
      );
    });

    testWidgets('context getters reflect subtree overrides', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            child: Builder(
              builder: (context) => AsyncStateWidgetDefaults.override(
                context: context,
                initialBuilder: customInitialBuilder,
                loadingBuilder: customLoadingBuilder,
                child: Builder(
                  builder: (nestedContext) {
                    expect(
                      nestedContext.initialStateWidget,
                      equals(customInitialBuilder),
                    );
                    expect(
                      nestedContext.loadingStateWidget,
                      equals(customLoadingBuilder),
                    );
                    expect(
                      nestedContext.emptyStateWidget,
                      equals(dummyEmptyBuilder),
                    );
                    expect(
                      nestedContext.errorStateWidget,
                      equals(dummyErrorBuilder),
                    );
                    return const SizedBox();
                  },
                ),
              ),
            ),
          ),
        ),
      );
    });

    for (final bool isSliver in [false, true]) {
      testWidgets('context getters build an empty '
          '${isSliver ? 'sliver' : 'box'} without a builder', (tester) async {
        final List<Widget> built = [];

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Builder(
              builder: (context) {
                built.addAll([
                  context.initialStateWidget(context, isSliver),
                  context.loadingStateWidget(
                    context,
                    const LoadingStateDetails(),
                    isSliver,
                  ),
                  context.errorStateWidget(
                    context,
                    ErrorStateDetails(
                      errorInfo: const ErrorInfo(message: 'error'),
                      error: StateError('error'),
                      stackTrace: StackTrace.empty,
                    ),
                    isSliver,
                  ),
                  context.emptyStateWidget(context, isSliver),
                ]);
                return const SizedBox();
              },
            ),
          ),
        );

        expect(built, hasLength(4));

        for (final Widget widget in built) {
          if (isSliver) {
            expect(widget, isA<SliverToBoxAdapter>());
            expect((widget as SliverToBoxAdapter).child, isNull);
          } else {
            expect(
              widget,
              isA<SizedBox>()
                  .having((box) => box.width, 'width', 0)
                  .having((box) => box.height, 'height', 0),
            );
          }
        }
      });
    }

    testWidgets('a custom widget shows the default loading widget', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            loadingBuilder: (_, details, _) => Text('${details.message}'),
            child: Builder(
              builder: (context) => context.loadingStateWidget(
                context,
                const LoadingStateDetails(message: 'Saving'),
                false,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Saving'), findsOneWidget);
    });

    // -------------------------------------------------------------------------
    // 7. Multi-level / 3-Tier Deep Override Tests
    // -------------------------------------------------------------------------
    testWidgets(
      '3-tier deep override correctly cascades changes down multiple levels and leaves parent scopes unchanged',
      (tester) async {
        Widget level3Initial(BuildContext context, bool isSliver) =>
            const SizedBox(key: Key('level3_initial'));

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateWidgetDefaults(
              // Level 1 (Root)
              initialBuilder: dummyInitialBuilder,
              loadingBuilder: dummyLoadingBuilder,
              emptyBuilder: dummyEmptyBuilder,
              errorBuilder: dummyErrorBuilder,
              child: Builder(
                builder: (level1Context) {
                  return AsyncStateWidgetDefaults.override(
                    // Level 2 (Overrides Loading)
                    context: level1Context,
                    loadingBuilder: customLoadingBuilder,
                    child: Builder(
                      builder: (level2Context) {
                        return AsyncStateWidgetDefaults.override(
                          // Level 3 (Overrides Initial)
                          context: level2Context,
                          initialBuilder: level3Initial,
                          child: Builder(
                            builder: (level3Context) {
                              // --- 1. LEVEL 3 SCOPE CHECKS ---
                              final AsyncStateWidgetDefaults level3Defaults =
                                  AsyncStateWidgetDefaults.of(level3Context);

                              // Level 3 custom override
                              expect(
                                level3Defaults.initialBuilder,
                                equals(level3Initial),
                              );
                              // Level 2 custom override (inherited)
                              expect(
                                level3Defaults.loadingBuilder,
                                equals(customLoadingBuilder),
                              );
                              // Level 1 root defaults (inherited)
                              expect(
                                level3Defaults.emptyBuilder,
                                equals(dummyEmptyBuilder),
                              );
                              expect(
                                level3Defaults.errorBuilder,
                                equals(dummyErrorBuilder),
                              );

                              // --- 2. LEVEL 2 SCOPE CHECKS (Must NOT have Level 3's initial override) ---
                              final AsyncStateWidgetDefaults level2Defaults =
                                  AsyncStateWidgetDefaults.of(level2Context);

                              expect(
                                level2Defaults.initialBuilder,
                                equals(dummyInitialBuilder),
                              ); // Still root default
                              expect(
                                level2Defaults.loadingBuilder,
                                equals(customLoadingBuilder),
                              ); // Level 2 override
                              expect(
                                level2Defaults.emptyBuilder,
                                equals(dummyEmptyBuilder),
                              );
                              expect(
                                level2Defaults.errorBuilder,
                                equals(dummyErrorBuilder),
                              );

                              // --- 3. LEVEL 1 ROOT SCOPE CHECKS (Must be 100% pristine) ---
                              final AsyncStateWidgetDefaults level1Defaults =
                                  AsyncStateWidgetDefaults.of(level1Context);

                              expect(
                                level1Defaults.initialBuilder,
                                equals(dummyInitialBuilder),
                              );
                              expect(
                                level1Defaults.loadingBuilder,
                                equals(dummyLoadingBuilder),
                              );
                              expect(
                                level1Defaults.emptyBuilder,
                                equals(dummyEmptyBuilder),
                              );
                              expect(
                                level1Defaults.errorBuilder,
                                equals(dummyErrorBuilder),
                              );

                              return const SizedBox();
                            },
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    testWidgets(
      'wrapping a sub-Navigator with override applies custom builders to all routes inside it',
      (tester) async {
        await tester.pumpWidget(
          AsyncStateWidgetDefaults(
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            child: TestApp(
              home: Builder(
                builder: (outerContext) {
                  // Scope a specific sub-flow / sub-navigator
                  return AsyncStateWidgetDefaults.override(
                    context: outerContext,
                    loadingBuilder: customLoadingBuilder,
                    child: SizedBox(
                      height: 400,
                      width: 400,
                      child: Navigator(
                        onGenerateRoute: (settings) {
                          return PageRouteBuilder<void>(
                            pageBuilder: (subRouteContext, _, _) {
                              final AsyncStateWidgetDefaults defaults =
                                  AsyncStateWidgetDefaults.of(subRouteContext);
                              return Text(
                                defaults.loadingBuilder == customLoadingBuilder
                                    ? 'Sub-Navigator Overridden'
                                    : 'Sub-Navigator Default',
                              );
                            },
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Route pushed inside sub-navigator inherits the override placed above the sub-navigator
        expect(find.text('Sub-Navigator Overridden'), findsOneWidget);
      },
    );

    // -------------------------------------------------------------------------
    // 8. Message resolver: updateShouldNotify
    // -------------------------------------------------------------------------

    test(
      'updateShouldNotify returns false when message resolver is unchanged',
      () {
        const AsyncStateWidgetDefaults previous = AsyncStateWidgetDefaults(
          initialBuilder: dummyInitialBuilder,
          loadingBuilder: dummyLoadingBuilder,
          emptyBuilder: dummyEmptyBuilder,
          errorBuilder: dummyErrorBuilder,
          messageResolver: dummyMessageResolver,
          child: SizedBox(),
        );

        const AsyncStateWidgetDefaults current = AsyncStateWidgetDefaults(
          initialBuilder: dummyInitialBuilder,
          loadingBuilder: dummyLoadingBuilder,
          emptyBuilder: dummyEmptyBuilder,
          errorBuilder: dummyErrorBuilder,
          messageResolver: dummyMessageResolver,
          child: SizedBox(),
        );

        expect(current.updateShouldNotify(previous), isFalse);
      },
    );

    test('updateShouldNotify returns true when message resolver changes', () {
      const AsyncStateWidgetDefaults previous = AsyncStateWidgetDefaults(
        initialBuilder: dummyInitialBuilder,
        loadingBuilder: dummyLoadingBuilder,
        emptyBuilder: dummyEmptyBuilder,
        errorBuilder: dummyErrorBuilder,
        messageResolver: dummyMessageResolver,
        child: SizedBox(),
      );

      const AsyncStateWidgetDefaults current = AsyncStateWidgetDefaults(
        initialBuilder: dummyInitialBuilder,
        loadingBuilder: dummyLoadingBuilder,
        emptyBuilder: dummyEmptyBuilder,
        errorBuilder: dummyErrorBuilder,
        messageResolver: customMessageResolver,
        child: SizedBox(),
      );

      expect(current.updateShouldNotify(previous), isTrue);
    });

    // -------------------------------------------------------------------------
    // 9. Message resolver: local resolver precedence
    // -------------------------------------------------------------------------

    testWidgets('local resolver takes precedence over parent resolver', (
      tester,
    ) async {
      String? resolvedMessage;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            messageResolver: dummyMessageResolver,
            child: Builder(
              builder: (context) {
                return AsyncStateWidgetDefaults.override(
                  context: context,
                  messageResolver: customMessageResolver,
                  child: Builder(
                    builder: (nestedContext) {
                      resolvedMessage = nestedContext.resolveMessage(
                        'profile.title',
                      );

                      return const SizedBox();
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );

      expect(resolvedMessage, 'custom:profile.title');
    });

    // -------------------------------------------------------------------------
    // 10. Message resolver: parent fallback
    // -------------------------------------------------------------------------

    testWidgets(
      'local resolver returning null falls through to parent resolver',
      (tester) async {
        String? resolvedMessage;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateWidgetDefaults(
              initialBuilder: dummyInitialBuilder,
              loadingBuilder: dummyLoadingBuilder,
              emptyBuilder: dummyEmptyBuilder,
              errorBuilder: dummyErrorBuilder,
              messageResolver: dummyMessageResolver,
              child: Builder(
                builder: (context) {
                  return AsyncStateWidgetDefaults.override(
                    context: context,
                    messageResolver: unhandledMessageResolver,
                    child: Builder(
                      builder: (nestedContext) {
                        resolvedMessage = nestedContext.resolveMessage(
                          'profile.title',
                        );

                        return const SizedBox();
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );

        expect(resolvedMessage, 'dummy:profile.title');
      },
    );

    testWidgets(
      'override without a local resolver falls through to parent resolver',
      (tester) async {
        String? resolvedMessage;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateWidgetDefaults(
              initialBuilder: dummyInitialBuilder,
              loadingBuilder: dummyLoadingBuilder,
              emptyBuilder: dummyEmptyBuilder,
              errorBuilder: dummyErrorBuilder,
              messageResolver: dummyMessageResolver,
              child: Builder(
                builder: (context) {
                  return AsyncStateWidgetDefaults.override(
                    context: context,
                    child: Builder(
                      builder: (nestedContext) {
                        resolvedMessage = nestedContext.resolveMessage(
                          'profile.title',
                        );

                        return const SizedBox();
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );

        expect(resolvedMessage, 'dummy:profile.title');
      },
    );

    // -------------------------------------------------------------------------
    // 11. Message resolver: original-message fallback
    // -------------------------------------------------------------------------

    testWidgets('returns original message when no resolver is configured', (
      tester,
    ) async {
      String? resolvedMessage;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            child: Builder(
              builder: (context) {
                resolvedMessage = context.resolveMessage('Original message');

                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(resolvedMessage, 'Original message');
    });

    testWidgets(
      'returns original message when all configured resolvers return null',
      (tester) async {
        String? resolvedMessage;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateWidgetDefaults(
              initialBuilder: dummyInitialBuilder,
              loadingBuilder: dummyLoadingBuilder,
              emptyBuilder: dummyEmptyBuilder,
              errorBuilder: dummyErrorBuilder,
              messageResolver: unhandledMessageResolver,
              child: Builder(
                builder: (context) {
                  return AsyncStateWidgetDefaults.override(
                    context: context,
                    messageResolver: unhandledMessageResolver,
                    child: Builder(
                      builder: (nestedContext) {
                        resolvedMessage = nestedContext.resolveMessage(
                          'Original message',
                        );

                        return const SizedBox();
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );

        expect(resolvedMessage, 'Original message');
      },
    );

    // -------------------------------------------------------------------------
    // 12. Message resolver: empty-string handling
    // -------------------------------------------------------------------------

    testWidgets('treats an empty string as a successfully resolved message', (
      tester,
    ) async {
      String? resolvedMessage;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateWidgetDefaults(
            initialBuilder: dummyInitialBuilder,
            loadingBuilder: dummyLoadingBuilder,
            emptyBuilder: dummyEmptyBuilder,
            errorBuilder: dummyErrorBuilder,
            messageResolver: emptyStringMessageResolver,
            child: Builder(
              builder: (context) {
                resolvedMessage = context.resolveMessage('profile.title');

                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(resolvedMessage, '');
    });

    // -------------------------------------------------------------------------
    // 13. Message resolver: no defaults in the tree
    // -------------------------------------------------------------------------

    testWidgets('returns the message unchanged without defaults', (
      tester,
    ) async {
      String? resolvedMessage;

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            resolvedMessage = context.resolveMessage('profile.title');
            return const SizedBox();
          },
        ),
      );

      expect(resolvedMessage, 'profile.title');
    });

    // -------------------------------------------------------------------------
    // 14. Message resolver: ancestor changes while override is mounted
    // -------------------------------------------------------------------------

    testWidgets('updates resolved message when ancestor resolver changes', (
      tester,
    ) async {
      late StateSetter updateHostState;
      bool useCustomParentResolver = false;
      String? resolvedMessage;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              updateHostState = setState;

              return AsyncStateWidgetDefaults(
                initialBuilder: dummyInitialBuilder,
                loadingBuilder: dummyLoadingBuilder,
                emptyBuilder: dummyEmptyBuilder,
                errorBuilder: dummyErrorBuilder,
                messageResolver: useCustomParentResolver
                    ? customMessageResolver
                    : dummyMessageResolver,
                child: Builder(
                  builder: (scopeContext) {
                    return AsyncStateWidgetDefaults.override(
                      context: scopeContext,
                      messageResolver: unhandledMessageResolver,
                      child: Builder(
                        builder: (nestedContext) {
                          resolvedMessage = nestedContext.resolveMessage(
                            'profile.title',
                          );

                          return Text(resolvedMessage ?? '<null>');
                        },
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(resolvedMessage, 'dummy:profile.title');
      expect(find.text('dummy:profile.title'), findsOneWidget);

      updateHostState(() {
        useCustomParentResolver = true;
      });

      await tester.pump();

      expect(resolvedMessage, 'custom:profile.title');
      expect(find.text('custom:profile.title'), findsOneWidget);
      expect(find.text('dummy:profile.title'), findsNothing);
    });

    // -------------------------------------------------------------------------
    // 15. Dependencies
    // -------------------------------------------------------------------------

    testWidgets('a widget depends on the defaults only when it uses them', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );
      DefaultLoadingStateBuilder loadingBuilder = (_, _, _) {
        return const Text('loading');
      };
      late StateSetter setDefaults;
      int dataBuilds = 0;

      // The same widget instance, so only a dependency rebuilds it.
      final Widget child = AsyncStateBuilder<String>(
        source: source,
        dataBuilder: (_, data, _) {
          dataBuilds++;
          return Text(data);
        },
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              setDefaults = setState;
              return AsyncStateWidgetDefaults(
                loadingBuilder: loadingBuilder,
                child: child,
              );
            },
          ),
        ),
      );

      expect(dataBuilds, 1);

      setDefaults(() {
        loadingBuilder = (_, _, _) => const Text('new loading');
      });
      await tester.pump();

      // The data state doesn't use the defaults.
      expect(dataBuilds, 1);

      source.emit(const AsyncLoading());
      await tester.pump();

      expect(find.text('new loading'), findsOneWidget);
    });
  });
}
