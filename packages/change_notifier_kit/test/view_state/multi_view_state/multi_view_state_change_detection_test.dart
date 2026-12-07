import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/mocks/view_state_notifiers.dart';

void main() {
  group('MultiViewState change detection', () {
    testWidgets(
      'does not rebuild or listen when a DataState with equal values is emitted',
      (tester) async {
        final provider1 = TestViewStateNotifier<String>(
          const DataState<String>('one'),
        );
        final provider2 = TestViewStateNotifier<String>(
          const DataState<String>('two'),
        );
        final provider3 = TestViewStateNotifier<String>(
          const DataState<String>('three'),
        );
        final provider4 = TestViewStateNotifier<String>(
          const DataState<String>('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [
              provider1.watch,
              provider2.watch,
              provider3.watch,
              provider4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);

        // New DataState object with the same value.
        // ignore: prefer_const_constructors
        provider2.emit(DataState<String>('two'));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
      },
    );

    testWidgets(
      'rebuilds and listens when one of four Data providers changes',
      (tester) async {
        final provider1 = TestViewStateNotifier<String>(
          const DataState<String>('one'),
        );
        final provider2 = TestViewStateNotifier<String>(
          const DataState<String>('two'),
        );
        final provider3 = TestViewStateNotifier<String>(
          const DataState<String>('three'),
        );
        final provider4 = TestViewStateNotifier<String>(
          const DataState<String>('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [
              provider1.watch,
              provider2.watch,
              provider3.watch,
              provider4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );
        expect(buildCount, 1);
        provider3.emit(const DataState<String>('three-new'));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);
      },
    );

    testWidgets(
      'does not react when a later Loading message changes but the aggregate stays the same',
      (tester) async {
        final provider1 = TestViewStateNotifier<String>(
          const LoadingState<String>('First', 0.2),
        );
        final provider2 = TestViewStateNotifier<String>(
          const LoadingState<String>('Second', 0.8),
        );
        final provider3 = TestViewStateNotifier<String>(
          const DataState<String>('three'),
        );
        final provider4 = TestViewStateNotifier<String>(
          const DataState<String>('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [
              provider1.watch,
              provider2.watch,
              provider3.watch,
              provider4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);

        // The combined record/list state changes, but the first loading
        // message and average progress remain unchanged.
        provider2.emit(const LoadingState<String>('Second changed', 0.8));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
      },
    );

    testWidgets('reacts when Loading aggregate progress changes', (
      tester,
    ) async {
      final provider1 = TestViewStateNotifier<String>(
        const LoadingState<String>('First', 0.2),
      );
      final provider2 = TestViewStateNotifier<String>(
        const LoadingState<String>('Second', 0.8),
      );
      final provider3 = TestViewStateNotifier<String>(
        const DataState<String>('three'),
      );
      final provider4 = TestViewStateNotifier<String>(
        const DataState<String>('four'),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          providers: () => [
            provider1.watch,
            provider2.watch,
            provider3.watch,
            provider4.watch,
          ],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      provider2.emit(const LoadingState<String>('Second', 0.9));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets('reacts when the first Loading provider message changes', (
      tester,
    ) async {
      final provider1 = TestViewStateNotifier<String>(
        const LoadingState<String>('First', 0.2),
      );
      final provider2 = TestViewStateNotifier<String>(
        const LoadingState<String>('Second', 0.8),
      );
      final provider3 = TestViewStateNotifier<String>(
        const DataState<String>('three'),
      );
      final provider4 = TestViewStateNotifier<String>(
        const DataState<String>('four'),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          providers: () => [
            provider1.watch,
            provider2.watch,
            provider3.watch,
            provider4.watch,
          ],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      provider1.emit(const LoadingState<String>('First changed', 0.2));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets(
      'does not react when a later Empty message changes but the aggregate stays the same',
      (tester) async {
        final provider1 = TestViewStateNotifier<String>(
          const EmptyState<String>('First'),
        );
        final provider2 = TestViewStateNotifier<String>(
          const EmptyState<String>('Second'),
        );
        final provider3 = TestViewStateNotifier<String>(
          const DataState<String>('three'),
        );
        final provider4 = TestViewStateNotifier<String>(
          const DataState<String>('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [
              provider1.watch,
              provider2.watch,
              provider3.watch,
              provider4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );
        provider2.emit(const EmptyState<String>('Second changed'));
        await tester.pump();
        expect(buildCount, 1);
        expect(listenerCount, 0);
      },
    );

    testWidgets('reacts when the first Empty provider message changes', (
      tester,
    ) async {
      final provider1 = TestViewStateNotifier<String>(
        const EmptyState<String>('First'),
      );
      final provider2 = TestViewStateNotifier<String>(
        const EmptyState<String>('Second'),
      );
      final provider3 = TestViewStateNotifier<String>(
        const DataState<String>('three'),
      );
      final provider4 = TestViewStateNotifier<String>(
        const DataState<String>('four'),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          providers: () => [
            provider1.watch,
            provider2.watch,
            provider3.watch,
            provider4.watch,
          ],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      provider1.emit(const EmptyState<String>('First changed'));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets(
      'uses the latest refresh callback from a later Empty provider without rebuilding or listening again',
      (tester) async {
        int oldRefreshCalls = 0;
        int newRefreshCalls = 0;

        final provider1 = TestViewStateNotifier<String>(
          const EmptyState<String>('First'),
        );

        final provider2 = TestViewStateNotifier<String>(
          EmptyState<String>('Second', () => oldRefreshCalls++),
        );

        int buildCount = 0;
        int listenerCount = 0;

        VoidCallback? builderRefresh;
        VoidCallback? listenerRefresh;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [provider1.watch, provider2.watch],
            callListenerOnInit: true,
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            onEmptyBuilder: (_, details) {
              builderRefresh = details.onRefresh;
              return const SizedBox();
            },
            onEmptyListener: (_, details) {
              listenerRefresh = details.onRefresh;
            },
          ),
        );

        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 1);
        expect(builderRefresh, isNotNull);
        expect(listenerRefresh, isNotNull);

        // The later provider's message and callback change.
        // The first message and refreshable notifier list remain unchanged.
        provider2.emit(
          EmptyState<String>('Second changed', () => newRefreshCalls++),
        );

        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 1);

        // Previously obtained callbacks must use the latest state callback.
        builderRefresh!();

        expect(oldRefreshCalls, 0);
        expect(newRefreshCalls, 1);

        listenerRefresh!();

        expect(oldRefreshCalls, 0);
        expect(newRefreshCalls, 2);
      },
    );

    testWidgets(
      'reacts when a refreshable Empty provider leaves the refresh set',
      (tester) async {
        final provider1 = TestViewStateNotifier<String>(
          const EmptyState<String>('First'),
        );

        final provider2 = TestViewStateNotifier<String>(
          EmptyState<String>('Second', () {}),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [provider1.watch, provider2.watch],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);

        // provider1 remains Empty with the same message.
        // provider2 is no longer Empty and is no longer refreshable.
        provider2.emit(const DataState<String>('two'));

        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);
      },
    );

    testWidgets('reacts when the set of refreshable Empty providers changes', (
      tester,
    ) async {
      final provider1 = TestViewStateNotifier<String>(
        const EmptyState<String>('First'),
      );

      final provider2 = TestViewStateNotifier<String>(
        const EmptyState<String>('Second'),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          providers: () => [provider1.watch, provider2.watch],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // Add a refresh operation without changing either Empty message.
      provider2.emit(EmptyState<String>('Second', () {}));

      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);

      // Remove the refresh operation while provider2 remains Empty.
      provider2.emit(const EmptyState<String>('Second'));

      await tester.pump();

      expect(buildCount, 3);
      expect(listenerCount, 2);
    });

    testWidgets(
      'ignores changes to a later Error when first error details and retry set stay the same',
      (tester) async {
        final firstError = StateError('first');
        final firstStackTrace = StackTrace.current;

        final secondError = StateError('second');
        final secondStackTrace = StackTrace.current;

        final changedSecondError = StateError('second-changed');
        final changedSecondStackTrace = StackTrace.current;

        int firstRetryCalls = 0;
        int secondRetryCalls = 0;

        final provider1 = TestViewStateNotifier<String>(
          ErrorState<String>(
            firstError,
            firstStackTrace,
            errorInfo: const ErrorInfo(message: 'First'),
            onRetry: () => firstRetryCalls++,
          ),
        );

        final provider2 = TestViewStateNotifier<String>(
          ErrorState<String>(
            secondError,
            secondStackTrace,
            errorInfo: const ErrorInfo(message: 'Second'),
            onRetry: () => secondRetryCalls++,
          ),
        );

        final provider3 = TestViewStateNotifier<String>(
          const DataState<String>('three'),
        );

        final provider4 = TestViewStateNotifier<String>(
          const DataState<String>('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        ErrorInfo? builtErrorInfo;
        Object? builtError;
        StackTrace? builtStackTrace;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [
              provider1.watch,
              provider2.watch,
              provider3.watch,
              provider4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            onErrorBuilder: (_, details) {
              builtErrorInfo = details.errorInfo;
              builtError = details.error;
              builtStackTrace = details.stackTrace;
              return const SizedBox();
            },
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);

        // The first Error provider supplies the aggregate details.
        expect(builtErrorInfo!.message, 'First');
        expect(builtError, same(firstError));
        expect(builtStackTrace, same(firstStackTrace));

        // Change every detail of the later Error provider.
        // Its retry callback remains available, so the retryable provider set
        // is unchanged.
        provider2.emit(
          ErrorState<String>(
            changedSecondError,
            changedSecondStackTrace,
            errorInfo: const ErrorInfo(message: 'Second changed'),
            onRetry: () => secondRetryCalls++,
          ),
        );

        await tester.pump();

        // The aggregate remains unchanged because provider1 is still the
        // first Error provider and the retryable provider set is unchanged.
        expect(buildCount, 1);
        expect(listenerCount, 0);

        expect(builtErrorInfo!.message, 'First');
        expect(builtError, same(firstError));
        expect(builtStackTrace, same(firstStackTrace));

        // Removing the later provider's retry callback changes the retryable
        // provider set, so the aggregate now meaningfully changes.
        provider2.emit(
          ErrorState<String>(
            changedSecondError,
            changedSecondStackTrace,
            errorInfo: const ErrorInfo(message: 'Second changed'),
          ),
        );

        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // The first Error provider still supplies the aggregate details.
        expect(builtErrorInfo!.message, 'First');
        expect(builtError, same(firstError));
        expect(builtStackTrace, same(firstStackTrace));

        // Changing the first Error provider's details changes the aggregate.
        final changedFirstError = StateError('first-changed');

        provider1.emit(
          ErrorState<String>(
            changedFirstError,
            firstStackTrace,
            errorInfo: const ErrorInfo(message: 'First changed'),
            onRetry: () => firstRetryCalls++,
          ),
        );

        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);

        expect(builtErrorInfo!.message, 'First changed');
        expect(builtError, same(changedFirstError));
        expect(builtStackTrace, same(firstStackTrace));
      },
    );
    testWidgets(
      'reacts when a retryable Error provider is removed from the retry set',
      (tester) async {
        int firstRetryCalls = 0;
        int secondRetryCalls = 0;

        final firstError = StateError('first');
        final secondError = StateError('second');

        final firstStackTrace = StackTrace.current;
        final secondStackTrace = StackTrace.current;

        final provider1 = TestViewStateNotifier<String>(
          ErrorState<String>(
            firstError,
            firstStackTrace,
            onRetry: () => firstRetryCalls++,
          ),
        );

        final provider2 = TestViewStateNotifier<String>(
          ErrorState<String>(
            secondError,
            secondStackTrace,
            onRetry: () => secondRetryCalls++,
          ),
        );

        final provider3 = TestViewStateNotifier<String>(
          const DataState<String>('three'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [
              provider1.watch,
              provider2.watch,
              provider3.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);

        provider2.emit(const DataState<String>('two'));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // The first provider remains retryable.
        expect(firstRetryCalls, 0);
        expect(secondRetryCalls, 0);
      },
    );

    testWidgets(
      'uses the latest retry callback from a later error provider without rebuilding or listening again',
      (tester) async {
        int firstRetryCalls = 0;
        int oldSecondRetryCalls = 0;
        int newSecondRetryCalls = 0;

        final provider1 = TestViewStateNotifier<String>(
          ErrorState<String>(
            StateError('first'),
            StackTrace.current,
            errorInfo: const ErrorInfo(message: 'First'),
            onRetry: () => firstRetryCalls++,
          ),
        );

        final secondError = StateError('second');
        final secondStackTrace = StackTrace.current;
        const secondErrorInfo = ErrorInfo(message: 'Second');

        final provider2 = TestViewStateNotifier<String>(
          ErrorState<String>(
            secondError,
            secondStackTrace,
            errorInfo: secondErrorInfo,
            onRetry: () => oldSecondRetryCalls++,
          ),
        );

        int buildCount = 0;
        int listenerCount = 0;

        VoidCallback? errorBuilderRetry;
        VoidCallback? errorListenerRetry;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [provider1.watch, provider2.watch],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            callListenerOnInit: true,
            onErrorBuilder: (_, details) {
              errorBuilderRetry = details.onRetry;
              return const SizedBox();
            },
            onErrorListener: (_, details) {
              errorListenerRetry = details.onRetry;
            },
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 1);
        expect(errorBuilderRetry, isNotNull);
        expect(errorListenerRetry, isNotNull);
        provider2.emit(
          ErrorState<String>(
            secondError,
            secondStackTrace,
            errorInfo: secondErrorInfo,
            onRetry: () => newSecondRetryCalls++,
          ),
        );

        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 1);

        errorBuilderRetry!.call();

        expect(firstRetryCalls, 1);
        expect(oldSecondRetryCalls, 0);
        expect(newSecondRetryCalls, 1);

        errorListenerRetry!.call();

        expect(firstRetryCalls, 2);
        expect(oldSecondRetryCalls, 0);
        expect(newSecondRetryCalls, 2);
      },
    );

    testWidgets('reacts when the set of retryable Error providers changes', (
      tester,
    ) async {
      final firstError = StateError('first');
      final firstStackTrace = StackTrace.current;

      final secondError = StateError('second');
      final secondStackTrace = StackTrace.current;

      int firstRetryCalls = 0;
      int secondRetryCalls = 0;

      final provider1 = TestViewStateNotifier<String>(
        ErrorState<String>(
          firstError,
          firstStackTrace,
          errorInfo: const ErrorInfo(message: 'First'),
          onRetry: () => firstRetryCalls++,
        ),
      );

      final provider2 = TestViewStateNotifier<String>(
        ErrorState<String>(
          secondError,
          secondStackTrace,
          errorInfo: const ErrorInfo(message: 'Second'),
        ),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          providers: () => [provider1.watch, provider2.watch],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // Add a retry operation to the later Error provider.
      provider2.emit(
        ErrorState<String>(
          secondError,
          secondStackTrace,
          errorInfo: const ErrorInfo(message: 'Second'),
          onRetry: () => secondRetryCalls++,
        ),
      );

      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);

      // Remove the retry operation again.
      provider2.emit(
        ErrorState<String>(
          secondError,
          secondStackTrace,
          errorInfo: const ErrorInfo(message: 'Second'),
        ),
      );

      await tester.pump();

      expect(buildCount, 3);
      expect(listenerCount, 2);
    });

    testWidgets(
      'reacts when the aggregate enters InitialState and ignores repeated InitialState',
      (tester) async {
        final provider1 = TestViewStateNotifier<String>(
          const DataState<String>('one'),
        );
        final provider2 = TestViewStateNotifier<String>(
          const DataState<String>('two'),
        );
        final provider3 = TestViewStateNotifier<String>(
          const DataState<String>('three'),
        );
        final provider4 = TestViewStateNotifier<String>(
          const DataState<String>('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => [
              provider1.watch,
              provider2.watch,
              provider3.watch,
              provider4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);

        // Data → Initial changes the aggregate.
        provider1.emit(const InitialState<String>());
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // Repeated Initial does not change the aggregate.
        provider1.emit(const InitialState<String>());
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // Initial → Loading changes the aggregate again.
        provider1.emit(const LoadingState<String>('loading', 0.2));
        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);
      },
    );

    testWidgets(
      'reacts to an aggregate change even when combined T stays equal',
      (tester) async {
        final provider1 = TestViewStateNotifier<String>(
          const DataState<String>('one'),
        );
        final provider2 = TestViewStateNotifier<String>(
          const DataState<String>('two'),
        );
        final provider3 = TestViewStateNotifier<String>(
          const DataState<String>('three'),
        );
        final provider4 = TestViewStateNotifier<String>(
          const DataState<String>('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer<bool>(
            providers: () {
              provider1.watch;
              provider2.watch;
              provider3.watch;
              provider4.watch;

              return true;
            },
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);

        provider3.emit(const LoadingState<String>('loading', 0.2));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        provider3.emit(const LoadingState<String>('loading', 0.2));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        provider3.emit(const LoadingState<String>('loading', 0.4));
        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);
      },
    );

    testWidgets(
      'ignores a combined T change while the aggregate remains Loading',
      (tester) async {
        final provider1 = TestViewStateNotifier<String>(
          const LoadingState<String>('First', 0.2),
        );
        final provider2 = TestViewStateNotifier<String>(
          const LoadingState<String>('Second', 0.8),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => (first: provider1.watch, second: provider2.watch),
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);

        // T changes because the second ViewState changes.
        // The aggregate does not change because provider1 remains the first
        // Loading provider and the average progress remains 0.5.
        provider2.emit(const LoadingState<String>('Second changed', 0.8));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
      },
    );

    testWidgets(
      'evaluates listenWhen and rebuildWhen only after a meaningful change',
      (tester) async {
        final provider = TestViewStateNotifier<String>(
          const LoadingState<String>('loading', 0.2),
        );

        int buildCount = 0;
        int listenerCount = 0;
        int listenWhenCalls = 0;
        int rebuildWhenCalls = 0;

        await tester.pumpWidget(
          _buildConsumer(
            providers: () => provider.watch,
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            listenWhen: (_, _) {
              listenWhenCalls++;
              return false;
            },
            rebuildWhen: (_, _) {
              rebuildWhenCalls++;
              return false;
            },
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);
        expect(listenWhenCalls, 0);
        expect(rebuildWhenCalls, 0);

        // Same aggregate.
        provider.emit(const LoadingState<String>('loading', 0.2));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
        expect(listenWhenCalls, 0);
        expect(rebuildWhenCalls, 0);

        // Aggregate changed, so both user filters are evaluated.
        provider.emit(const LoadingState<String>('loading', 0.3));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
        expect(listenWhenCalls, 1);
        expect(rebuildWhenCalls, 1);
      },
    );

    testWidgets('applies listenWhen and rebuildWhen independently', (
      tester,
    ) async {
      final provider = TestViewStateNotifier<String>(
        const LoadingState<String>('loading', 0.2),
      );

      int buildCount = 0;
      int listenerCount = 0;

      bool allowBuild = true;
      bool allowListen = false;

      await tester.pumpWidget(
        _buildConsumer(
          providers: () => provider.watch,
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
          listenWhen: (_, _) => allowListen,
          rebuildWhen: (_, _) => allowBuild,
        ),
      );

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // Rebuild only.
      provider.emit(const LoadingState<String>('loading', 0.3));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 0);

      // Listen only.
      allowBuild = false;
      allowListen = true;

      provider.emit(const LoadingState<String>('loading', 0.4));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets('passes the correct previous and current states to filters', (
      tester,
    ) async {
      final provider = TestViewStateNotifier<String>(
        const LoadingState<String>('loading', 0.2),
      );

      final listenTransitions = <(double?, double?)>[];
      final rebuildTransitions = <(double?, double?)>[];

      int buildCount = 0;
      int listenerCount = 0;

      double? progressOf(Object? state) {
        return state is LoadingState<String> ? state.progress : null;
      }

      await tester.pumpWidget(
        _buildConsumer(
          providers: () => provider.watch,
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
          listenWhen: (previous, current) {
            listenTransitions.add((progressOf(previous), progressOf(current)));
            return false;
          },
          rebuildWhen: (previous, current) {
            rebuildTransitions.add((progressOf(previous), progressOf(current)));
            return false;
          },
        ),
      );

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // First update: 0.2 -> 0.3.
      provider.emit(const LoadingState<String>('loading', 0.3));
      await tester.pump();

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // Second update: 0.3 -> 0.4.
      // The previous state must be the immediately preceding state (0.3),
      // even though both filters rejected the previous update.
      provider.emit(const LoadingState<String>('loading', 0.4));
      await tester.pump();

      expect(buildCount, 1);
      expect(listenerCount, 0);

      expect(listenTransitions, [(0.2, 0.3), (0.3, 0.4)]);

      expect(rebuildTransitions, [(0.2, 0.3), (0.3, 0.4)]);
    });
  });
}

Widget _buildConsumer<T>({
  required MultiStateListenables<T> providers,
  required VoidCallback onBuild,
  required VoidCallback onListen,
  ErrorStateBuilder? onErrorBuilder,
  ErrorStateListener? onErrorListener,
  EmptyStateBuilder? onEmptyBuilder,
  EmptyStateListener? onEmptyListener,
  ListenWhen<T>? listenWhen,
  RebuildWhen<T>? rebuildWhen,
  bool callListenerOnInit = false,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: ViewStateConsumer<T>.multi(
      callListenerOnInit: callListenerOnInit,
      listenables: providers,
      initialBuilder: (_) {
        onBuild();
        return const SizedBox();
      },
      loadingBuilder: (_, _) {
        onBuild();
        return const SizedBox();
      },
      emptyBuilder: (context, details) {
        onBuild();
        return onEmptyBuilder?.call(context, details) ?? const SizedBox();
      },
      errorBuilder: (context, details) {
        onBuild();
        return onErrorBuilder?.call(context, details) ?? const SizedBox();
      },
      dataBuilder: (_, _, _) {
        onBuild();
        return const SizedBox();
      },
      initialStateListener: (_) => onListen(),
      loadingStateListener: (_, _) => onListen(),
      emptyStateListener: (context, details) {
        onListen();
        onEmptyListener?.call(context, details);
      },
      errorStateListener: (context, details) {
        onListen();
        onErrorListener?.call(context, details);
      },
      dataStateListener: (_, _) => onListen(),
      listenWhen: listenWhen,
      rebuildWhen: rebuildWhen,
    ),
  );
}
