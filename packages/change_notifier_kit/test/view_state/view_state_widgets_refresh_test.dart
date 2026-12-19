// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shared/mocks/future_notifier.dart';
import '../shared/mocks/view_state_notifiers.dart';

typedef _WidgetFactory =
    Widget Function(
      ViewStateNotifier<String> listenable,
      _CapturedCallbacks callbacks,
    );

class _CapturedCallbacks {
  bool wasDelivered = false;

  VoidCallback? onRetry;
  VoidCallback? onRefresh;

  void capture({VoidCallback? onRetry, VoidCallback? onRefresh}) {
    wasDelivered = true;
    this.onRetry = onRetry;
    this.onRefresh = onRefresh;
  }
}

class _ViewStateWidgetVariant {
  const _ViewStateWidgetVariant({
    required this.name,
    required this.createWidget,
  });

  final String name;
  final _WidgetFactory createWidget;
}

final _viewStateWidgetVariants = <_ViewStateWidgetVariant>[
  _ViewStateWidgetVariant(
    name: 'ViewStateBuilder',
    createWidget: (listenable, capture) {
      return ViewStateBuilder<String>(
        listenable: listenable,
        emptyBuilder: (_, details) {
          capture.capture(onRefresh: details.onRefresh);
          return const SizedBox();
        },
        errorBuilder: (_, details) {
          capture.capture(onRetry: details.onRetry);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
      );
    },
  ),
  _ViewStateWidgetVariant(
    name: 'ViewStateListener',
    createWidget: (listenable, capture) {
      return ViewStateListener<String>(
        listenable: listenable,
        emptyStateListener: (_, details) {
          capture.capture(onRefresh: details.onRefresh);
        },
        errorStateListener: (_, details) {
          capture.capture(onRetry: details.onRetry);
        },
        child: const SizedBox(),
      );
    },
  ),
  _ViewStateWidgetVariant(
    name: 'ViewStateConsumer',
    createWidget: (listenable, capture) {
      return ViewStateConsumer<String>(
        listenable: listenable,
        emptyBuilder: (_, details) {
          capture.capture(onRefresh: details.onRefresh);
          return const SizedBox();
        },
        errorBuilder: (_, details) {
          capture.capture(onRetry: details.onRetry);
          return const SizedBox();
        },
        emptyStateListener: (_, details) {
          capture.capture(onRefresh: details.onRefresh);
        },
        errorStateListener: (_, details) {
          capture.capture(onRetry: details.onRetry);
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

void _emitState(
  ViewStateNotifier<String> notifier, {
  required bool isError,
  VoidCallback? callback,
}) {
  if (isError) {
    notifier.state = ErrorState<String>(
      Exception('Test'),
      StackTrace.current,
      onRetry: callback,
    );
  } else {
    notifier.state = EmptyState<String>('No items found', callback);
  }
}

VoidCallback? _getCapturedCallback(
  _CapturedCallbacks capture, {
  required bool isError,
}) {
  return isError ? capture.onRetry : capture.onRefresh;
}

Future<void> _testImplicitRefresh({
  required WidgetTester tester,
  required _ViewStateWidgetVariant variant,
  required bool isError,
}) async {
  var buildCalls = 0;

  final notifier = MockFutureNotifier<String>(
    buildImpl: () => 'data${++buildCalls}',
  );
  addTearDown(notifier.dispose);

  await tester.pumpAndSettle();

  final capture = _CapturedCallbacks();

  await tester.pumpWidget(_host(variant.createWidget(notifier, capture)));
  await tester.pumpAndSettle();

  expect(notifier.state, const DataState<String>('data1'));
  expect(buildCalls, 1);

  _emitState(notifier, isError: isError);
  await tester.pump();

  expect(capture.wasDelivered, isTrue);

  final callback = _getCapturedCallback(capture, isError: isError);

  expect(callback, isNotNull);

  callback!();

  expect(notifier.refreshCalls, 1);

  await tester.pumpAndSettle();

  expect(buildCalls, 2);
  expect(notifier.state, const DataState<String>('data2'));
}

Future<void> _testExplicitCallback({
  required WidgetTester tester,
  required _ViewStateWidgetVariant variant,
  required bool isError,
}) async {
  var buildCalls = 0;
  var explicitCallbackCalls = 0;

  final notifier = MockFutureNotifier<String>(
    buildImpl: () => 'data${++buildCalls}',
  );
  addTearDown(notifier.dispose);

  await tester.pumpAndSettle();

  final capture = _CapturedCallbacks();

  await tester.pumpWidget(_host(variant.createWidget(notifier, capture)));
  await tester.pumpAndSettle();

  void explicitCallback() {
    explicitCallbackCalls++;
  }

  _emitState(notifier, isError: isError, callback: explicitCallback);
  await tester.pump();

  expect(capture.wasDelivered, isTrue);

  final callback = _getCapturedCallback(capture, isError: isError);

  expect(callback, same(explicitCallback));

  callback!();

  expect(explicitCallbackCalls, 1);
  expect(notifier.refreshCalls, 0);
}

Future<void> _testRegularNotifier({
  required WidgetTester tester,
  required _ViewStateWidgetVariant variant,
  required bool isError,
}) async {
  final notifier = TestViewStateNotifier<String>(
    const DataState<String>('initial'),
  );
  addTearDown(notifier.dispose);

  final capture = _CapturedCallbacks();

  await tester.pumpWidget(_host(variant.createWidget(notifier, capture)));

  _emitState(notifier, isError: isError);
  await tester.pump();

  expect(capture.wasDelivered, isTrue);

  expect(_getCapturedCallback(capture, isError: isError), isNull);
}

void main() {
  group('ViewState widgets async refresh fallback', () {
    for (final variant in _viewStateWidgetVariants) {
      group(variant.name, () {
        for (final isError in [true, false]) {
          final stateName = isError
              ? 'ErrorState.onRetry'
              : 'EmptyState.onRefresh';

          group(stateName, () {
            testWidgets('uses async notifier refresh when callback is null', (
              tester,
            ) async {
              await _testImplicitRefresh(
                tester: tester,
                variant: variant,
                isError: isError,
              );
            });

            testWidgets(
              'prefers the explicit state callback over notifier refresh',
              (tester) async {
                await _testExplicitCallback(
                  tester: tester,
                  variant: variant,
                  isError: isError,
                );
              },
            );

            testWidgets(
              'does not provide an implicit callback for a regular ViewState notifier',
              (tester) async {
                await _testRegularNotifier(
                  tester: tester,
                  variant: variant,
                  isError: isError,
                );
              },
            );
          });
        }
      });
    }
  });
}
