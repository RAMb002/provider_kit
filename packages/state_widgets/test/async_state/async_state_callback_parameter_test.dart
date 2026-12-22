import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

void main() {
  group('AsyncStateConsumer callback parameters', () {
    Widget wrap(Widget child) {
      return Directionality(textDirection: TextDirection.ltr, child: child);
    }

    Widget buildConsumer<T>({
      required TestAsyncSource<T> source,
      InitialStateBuilder? initialBuilder,
      LoadingStateBuilder? loadingBuilder,
      EmptyStateBuilder? emptyBuilder,
      ErrorStateBuilder? errorBuilder,
      required DataStateBuilder<T> dataBuilder,
      InitialStateListener? onInitial,
      LoadingStateListener? onLoading,
      ErrorStateListener? onError,
      DataStateListener<T>? onData,
      bool isSliver = false,
      Widget? child,
    }) {
      return wrap(
        AsyncStateWidgetDefaults(
          initialBuilder: (_, _) => const SizedBox(),
          loadingBuilder: (_, _, _) => const SizedBox(),
          emptyBuilder: (_, _, _) => const SizedBox(),
          errorBuilder: (_, _, _) => const SizedBox(),
          child: AsyncStateConsumer<T>(
            source: (_) => source,
            initialBuilder: initialBuilder,
            loadingBuilder: loadingBuilder,
            emptyBuilder: emptyBuilder,
            errorBuilder: errorBuilder,
            dataBuilder: dataBuilder,
            onInitial: onInitial,
            onLoading: onLoading,
            onError: onError,
            onData: onData,
            isSliver: isSliver,
            child: child,
          ),
        ),
      );
    }

    // -------------------------------------------------------------------------
    // AsyncInitial
    // -------------------------------------------------------------------------

    testWidgets('forwards BuildContext to AsyncInitial builder', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      BuildContext? capturedContext;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          initialBuilder: (context) {
            capturedContext = context;
            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(const AsyncInitial());
      await tester.pump();

      expect(capturedContext, isA<BuildContext>());
    });

    testWidgets('forwards BuildContext to AsyncInitial listener', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      BuildContext? capturedContext;
      int listenerCalls = 0;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          onInitial: (context) {
            capturedContext = context;
            listenerCalls++;
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(const AsyncInitial());
      await tester.pump();

      expect(listenerCalls, 1);
      expect(capturedContext, isA<BuildContext>());
    });

    // -------------------------------------------------------------------------
    // AsyncLoading
    // -------------------------------------------------------------------------

    testWidgets('forwards BuildContext and LoadingStateDetails to builder', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      BuildContext? capturedContext;
      LoadingStateDetails? capturedDetails;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          loadingBuilder: (context, details) {
            capturedContext = context;
            capturedDetails = details;
            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(const AsyncLoading('Fetching profile', 0.75));
      await tester.pump();

      expect(capturedContext, isA<BuildContext>());
      expect(capturedDetails, isNotNull);
      expect(capturedDetails!.message, 'Fetching profile');
      expect(capturedDetails!.progress, 0.75);
    });

    testWidgets('forwards BuildContext and LoadingStateDetails to listener', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      BuildContext? capturedContext;
      LoadingStateDetails? capturedDetails;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          onLoading: (context, details) {
            capturedContext = context;
            capturedDetails = details;
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(const AsyncLoading('Fetching profile', 0.75));
      await tester.pump();

      expect(capturedContext, isA<BuildContext>());
      expect(capturedDetails, isNotNull);
      expect(capturedDetails!.message, 'Fetching profile');
      expect(capturedDetails!.progress, 0.75);
    });

    testWidgets('forwards null AsyncLoading progress unchanged', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      double? capturedBuilderProgress;
      double? capturedListenerProgress;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          loadingBuilder: (_, details) {
            capturedBuilderProgress = details.progress;
            return const SizedBox();
          },
          onLoading: (_, details) {
            capturedListenerProgress = details.progress;
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(const AsyncLoading('Progress unavailable'));
      await tester.pump();

      expect(capturedBuilderProgress, isNull);
      expect(capturedListenerProgress, isNull);
    });

    // -------------------------------------------------------------------------
    // Empty data
    // -------------------------------------------------------------------------

    testWidgets('forwards BuildContext to emptyBuilder', (tester) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource(
        const AsyncData(['data']),
      );

      BuildContext? capturedContext;
      int emptyBuilderCalls = 0;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          emptyBuilder: (context, onReload) {
            capturedContext = context;
            emptyBuilderCalls++;
            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(const AsyncData([]));
      await tester.pump();

      expect(capturedContext, isA<BuildContext>());
      expect(emptyBuilderCalls, 1);
    });

    // -------------------------------------------------------------------------
    // AsyncError
    // -------------------------------------------------------------------------

    testWidgets('forwards BuildContext and ErrorStateDetails to builder', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      const ErrorInfo expectedErrorInfo = ErrorInfo(
        message: 'Mapped network error',
        code: 'network_error',
      );

      final StateError expectedError = StateError('Request failed');
      final StackTrace expectedStackTrace = StackTrace.current;

      bool retryCalled = false;

      void expectedRetry() {
        retryCalled = true;
      }

      BuildContext? capturedContext;
      ErrorStateDetails? capturedDetails;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          errorBuilder: (context, details) {
            capturedContext = context;
            capturedDetails = details;
            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(
        AsyncError(
          expectedError,
          expectedStackTrace,
          errorInfo: expectedErrorInfo,
          onRetry: expectedRetry,
        ),
      );
      await tester.pump();

      expect(capturedContext, isA<BuildContext>());
      expect(capturedDetails, isNotNull);

      expect(capturedDetails!.errorInfo, same(expectedErrorInfo));
      expect(capturedDetails!.error, same(expectedError));
      expect(capturedDetails!.stackTrace, same(expectedStackTrace));
      expect(capturedDetails!.onRetry, same(expectedRetry));

      capturedDetails!.onRetry!();

      expect(retryCalled, isTrue);
    });

    testWidgets('forwards BuildContext and ErrorStateDetails to listener', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      const ErrorInfo expectedErrorInfo = ErrorInfo(
        message: 'Mapped network error',
        code: 'network_error',
      );

      final StateError expectedError = StateError('Request failed');
      final StackTrace expectedStackTrace = StackTrace.current;

      bool retryCalled = false;

      void expectedRetry() {
        retryCalled = true;
      }

      BuildContext? capturedContext;
      ErrorStateDetails? capturedDetails;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          onError: (context, details) {
            capturedContext = context;
            capturedDetails = details;
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(
        AsyncError(
          expectedError,
          expectedStackTrace,
          errorInfo: expectedErrorInfo,
          onRetry: expectedRetry,
        ),
      );
      await tester.pump();

      expect(capturedContext, isA<BuildContext>());
      expect(capturedDetails, isNotNull);

      expect(capturedDetails!.errorInfo, same(expectedErrorInfo));
      expect(capturedDetails!.error, same(expectedError));
      expect(capturedDetails!.stackTrace, same(expectedStackTrace));
      expect(capturedDetails!.onRetry, same(expectedRetry));

      capturedDetails!.onRetry!();

      expect(retryCalled, isTrue);
    });

    // -------------------------------------------------------------------------
    // AsyncData
    // -------------------------------------------------------------------------

    testWidgets('forwards BuildContext, data, and child to AsyncData builder', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );

      const SizedBox child = SizedBox(key: Key('prebuilt-child'));

      BuildContext? capturedContext;
      String? capturedData;
      Widget? capturedChild;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          child: child,
          dataBuilder: (context, data, childWidget) {
            capturedContext = context;
            capturedData = data;
            capturedChild = childWidget;
            return const SizedBox();
          },
        ),
      );

      source.emit(const AsyncData('updated'));
      await tester.pump();

      expect(capturedContext, isA<BuildContext>());
      expect(capturedData, 'updated');
      expect(capturedChild, same(child));
    });

    testWidgets('forwards BuildContext and data to AsyncData listener', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );

      BuildContext? capturedContext;
      String? capturedData;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          onData: (context, data) {
            capturedContext = context;
            capturedData = data;
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(const AsyncData('updated'));
      await tester.pump();

      expect(capturedContext, isA<BuildContext>());
      expect(capturedData, 'updated');
    });
  });
}
