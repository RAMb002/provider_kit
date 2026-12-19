import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';


import '../../../../change_notifier_kit/test/shared/mocks/view_state_notifiers.dart';
import '../../../../change_notifier_kit/test/shared/mocks/future_notifier.dart';


typedef _CallbackCapture = void Function({
  VoidCallback? onRetry,
  VoidCallback? onRefresh,
});
typedef _WidgetFactory = Widget Function(_CallbackCapture capture);

class _ViewStateWidgetVariant {
  const _ViewStateWidgetVariant({
    required this.name,
    required this.withFutureNotifier,
    required this.withRegularNotifier,
  });

  final String name;
  final _WidgetFactory withFutureNotifier;
  final _WidgetFactory withRegularNotifier;
}

final _viewStateWidgetVariants = <_ViewStateWidgetVariant>[
  _ViewStateWidgetVariant(
    name: 'ViewStateBuilder',
    withFutureNotifier: (capture) {
      return ViewStateBuilder.of<MockFutureNotifier<String>, String>(
        emptyBuilder: (_, details) {
          capture(onRefresh: details.onRefresh);
          return const SizedBox();
        },
        errorBuilder: (_, details) {
          capture(onRetry: details.onRetry);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
      );
    },
    withRegularNotifier: (capture) {
      return ViewStateBuilder.of<TestViewStateNotifier<String>, String>(
        emptyBuilder: (_, details) {
          capture(onRefresh: details.onRefresh);
          return const SizedBox();
        },
        errorBuilder: (_, details) {
          capture(onRetry: details.onRetry);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
      );
    },
  ),
  _ViewStateWidgetVariant(
    name: 'ViewStateListener',
    withFutureNotifier: (capture) {
      return ViewStateListener.of<MockFutureNotifier<String>, String>(
        emptyStateListener: (_, details) {
          capture(onRefresh: details.onRefresh);
        },
        errorStateListener: (_, details) {
          capture(onRetry: details.onRetry);
        },
        child: const SizedBox(),
      );
    },
    withRegularNotifier: (capture) {
      return ViewStateListener.of<TestViewStateNotifier<String>, String>(
        emptyStateListener: (_, details) {
          capture(onRefresh: details.onRefresh);
        },
        errorStateListener: (_, details) {
          capture(onRetry: details.onRetry);
        },
        child: const SizedBox(),
      );
    },
  ),
  _ViewStateWidgetVariant(
    name: 'ViewStateConsumer',
    withFutureNotifier: (capture) {
      return ViewStateConsumer.of<MockFutureNotifier<String>, String>(
        emptyBuilder: (_, details) {
          capture(onRefresh: details.onRefresh);
          return const SizedBox();
        },
        errorBuilder: (_, details) {
          capture(onRetry: details.onRetry);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
        child: const SizedBox(),
      );
    },
    withRegularNotifier: (capture) {
      return ViewStateConsumer.of<TestViewStateNotifier<String>, String>(
        emptyBuilder: (_, details) {
          capture(onRefresh: details.onRefresh);
          return const SizedBox();
        },
        errorBuilder: (_, details) {
          capture(onRetry: details.onRetry);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
        child: const SizedBox(),
      );
    },
  ),
];

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

void main() {
  group('ViewState widgets shared Provider callback behavior', () {
    for (final variant in _viewStateWidgetVariants) {
      group(variant.name, () {
        group('ErrorState.onRetry', () {
          testWidgets(
            'uses the Provider-resolved async notifier refresh when onRetry is null',
            (tester) async {
              var buildCalls = 0;
              final provider = MockFutureNotifier<String>(
                buildImpl: () => 'data${++buildCalls}',
              );
              addTearDown(provider.dispose);

              await tester.pumpAndSettle();

              VoidCallback? capturedOnRetry;
              await tester.pumpWidget(
                _host(
                  ChangeNotifierProvider<MockFutureNotifier<String>>.value(
                    value: provider,
                    child: variant.withFutureNotifier(
                      ({onRetry, onRefresh}) {
                        capturedOnRetry = onRetry;
                      },
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              expect(provider.state, const DataState<String>('data1'));
              expect(buildCalls, 1);

              provider.state = ErrorState<String>(
                Exception('Test'),
                StackTrace.current,
                onRetry: null,
              );
              await tester.pump();

              expect(capturedOnRetry, isNotNull);
              capturedOnRetry!();

              expect(provider.refreshCalls, 1);
              await tester.pumpAndSettle();

              expect(buildCalls, 2);
              expect(provider.state, const DataState<String>('data2'));
            },
          );

          testWidgets(
            'prefers explicit ErrorState.onRetry over notifier refresh',
            (tester) async {
              var buildCalls = 0;
              var explicitRetryCalls = 0;
              final provider = MockFutureNotifier<String>(
                buildImpl: () => 'data${++buildCalls}',
              );
              addTearDown(provider.dispose);

              await tester.pumpAndSettle();

              VoidCallback? capturedOnRetry;
              await tester.pumpWidget(
                _host(
                  ChangeNotifierProvider<MockFutureNotifier<String>>.value(
                    value: provider,
                    child: variant.withFutureNotifier(
                      ({onRetry, onRefresh}) {
                        capturedOnRetry = onRetry;
                      },
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              void explicitOnRetry() {
                explicitRetryCalls++;
              }

              provider.state = ErrorState<String>(
                Exception('Test'),
                StackTrace.current,
                onRetry: explicitOnRetry,
              );
              await tester.pump();

              expect(capturedOnRetry, same(explicitOnRetry));
              capturedOnRetry!();

              expect(explicitRetryCalls, 1);
              expect(provider.refreshCalls, 0);
            },
          );

          testWidgets(
            'does not provide an implicit retry callback for a regular ViewState notifier',
            (tester) async {
              final provider = TestViewStateNotifier<String>(
                ErrorState<String>(Exception('Test'), StackTrace.current),
              );
              addTearDown(provider.dispose);

              VoidCallback? capturedOnRetry;
              await tester.pumpWidget(
                _host(
                  ChangeNotifierProvider<TestViewStateNotifier<String>>.value(
                    value: provider,
                    child: variant.withRegularNotifier(
                      ({onRetry, onRefresh}) {
                        capturedOnRetry = onRetry;
                      },
                    ),
                  ),
                ),
              );

              expect(capturedOnRetry, isNull);
            },
          );
        });

        group('EmptyState.onRefresh', () {
          testWidgets(
            'uses the Provider-resolved async notifier refresh when onRefresh is null',
            (tester) async {
              var buildCalls = 0;
              final provider = MockFutureNotifier<String>(
                buildImpl: () => 'data${++buildCalls}',
              );
              addTearDown(provider.dispose);

              await tester.pumpAndSettle();

              VoidCallback? capturedOnRefresh;
              await tester.pumpWidget(
                _host(
                  ChangeNotifierProvider<MockFutureNotifier<String>>.value(
                    value: provider,
                    child: variant.withFutureNotifier(
                      ({onRetry, onRefresh}) {
                        capturedOnRefresh = onRefresh;
                      },
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              expect(provider.state, const DataState<String>('data1'));
              expect(buildCalls, 1);

              provider.state = const EmptyState<String>('No items found');
              await tester.pump();

              expect(capturedOnRefresh, isNotNull);
              capturedOnRefresh!();

              expect(provider.refreshCalls, 1);
              await tester.pumpAndSettle();

              expect(buildCalls, 2);
              expect(provider.state, const DataState<String>('data2'));
            },
          );

          testWidgets(
            'prefers explicit EmptyState.onRefresh over notifier refresh',
            (tester) async {
              var buildCalls = 0;
              var explicitRefreshCalls = 0;
              final provider = MockFutureNotifier<String>(
                buildImpl: () => 'data${++buildCalls}',
              );
              addTearDown(provider.dispose);

              await tester.pumpAndSettle();

              VoidCallback? capturedOnRefresh;
              await tester.pumpWidget(
                _host(
                  ChangeNotifierProvider<MockFutureNotifier<String>>.value(
                    value: provider,
                    child: variant.withFutureNotifier(
                      ({onRetry, onRefresh}) {
                        capturedOnRefresh = onRefresh;
                      },
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              void explicitOnRefresh() {
                explicitRefreshCalls++;
              }

              provider.state = EmptyState<String>(
                'No items found',
                explicitOnRefresh,
              );
              await tester.pump();

              expect(capturedOnRefresh, same(explicitOnRefresh));
              capturedOnRefresh!();

              expect(explicitRefreshCalls, 1);
              expect(provider.refreshCalls, 0);
            },
          );

          testWidgets(
            'does not provide an implicit refresh callback for a regular ViewState notifier',
            (tester) async {
              final provider = TestViewStateNotifier<String>(
                const EmptyState<String>('No items found'),
              );
              addTearDown(provider.dispose);

              VoidCallback? capturedOnRefresh;
              await tester.pumpWidget(
                _host(
                  ChangeNotifierProvider<TestViewStateNotifier<String>>.value(
                    value: provider,
                    child: variant.withRegularNotifier(
                      ({onRetry, onRefresh}) {
                        capturedOnRefresh = onRefresh;
                      },
                    ),
                  ),
                ),
              );

              expect(capturedOnRefresh, isNull);
            },
          );
        });
      });
    }
  });
}
