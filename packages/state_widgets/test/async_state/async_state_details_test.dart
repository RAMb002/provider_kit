import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

/// Hosts [child] under defaults with [messageResolver].
Widget _host(StateMessageResolver messageResolver, Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: AsyncStateWidgetDefaults(
      messageResolver: messageResolver,
      child: child,
    ),
  );
}

void main() {
  group('ErrorStateDetails', () {
    test('message and code come from errorInfo', () {
      const ErrorStateDetails details = ErrorStateDetails(
        errorInfo: ErrorInfo(message: 'Failed', code: 'failed'),
        error: 'error',
        stackTrace: StackTrace.empty,
      );

      expect(details.message, 'Failed');
      expect(details.code, 'failed');
      expect(details.onRetry, isNull);
    });
  });

  group('Message resolution', () {
    testWidgets('keeps the same ErrorInfo when the message is unchanged', (
      tester,
    ) async {
      const ErrorInfo errorInfo = ErrorInfo(message: 'Failed', code: 'failed');
      ErrorStateDetails? details;

      await tester.pumpWidget(
        _host(
          (_, message) => message,
          AsyncStateView<String>(
            state: AsyncError(
              StateError('failed'),
              StackTrace.empty,
              errorInfo: errorInfo,
            ),
            errorBuilder: (_, value) {
              details = value;
              return const SizedBox();
            },
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      expect(details!.errorInfo, same(errorInfo));
    });

    testWidgets('keeps the code when the message is resolved', (tester) async {
      ErrorStateDetails? details;

      await tester.pumpWidget(
        _host(
          (_, message) => 'resolved:$message',
          AsyncStateView<String>(
            state: AsyncError(
              StateError('failed'),
              StackTrace.empty,
              errorInfo: const ErrorInfo(message: 'error.key', code: 'failed'),
            ),
            errorBuilder: (_, value) {
              details = value;
              return const SizedBox();
            },
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      expect(
        details!.errorInfo,
        const ErrorInfo(message: 'resolved:error.key', code: 'failed'),
      );
    });

    testWidgets('resolves the default ErrorInfo of an AsyncError', (
      tester,
    ) async {
      final StateError error = StateError('failed');
      ErrorStateDetails? details;

      await tester.pumpWidget(
        _host(
          (_, message) => 'resolved:$message',
          AsyncStateView<String>(
            state: AsyncError(error, StackTrace.empty),
            errorBuilder: (_, value) {
              details = value;
              return const SizedBox();
            },
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      expect(
        details!.message,
        'resolved:${AsyncError<String>(error, StackTrace.empty).message}',
      );
    });

    testWidgets('leaves a loading state without message unresolved', (
      tester,
    ) async {
      int resolverCalls = 0;
      LoadingStateDetails? details;

      await tester.pumpWidget(
        _host(
          (_, message) {
            resolverCalls++;
            return message;
          },
          AsyncStateView<String>(
            state: const AsyncLoading(null, 0.5),
            loadingBuilder: (_, value) {
              details = value;
              return const SizedBox();
            },
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      expect(details!.message, isNull);
      expect(details!.progress, 0.5);
      expect(resolverCalls, 0);
    });

    testWidgets('resolves messages only for the listeners that are given', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource();
      int resolverCalls = 0;
      int dataCalls = 0;

      await tester.pumpWidget(
        _host(
          (_, message) {
            resolverCalls++;
            return message;
          },
          AsyncStateListener<String>(
            source: (_) => source,
            onData: (_, _) => dataCalls++,
            child: const SizedBox(),
          ),
        ),
      );

      source.emit(const AsyncLoading('Loading'));
      source.emit(AsyncError(StateError('failed'), StackTrace.empty));
      source.emit(const AsyncData('data'));
      await tester.pump();

      expect(dataCalls, 1);
      expect(resolverCalls, 0);
    });
  });
}
