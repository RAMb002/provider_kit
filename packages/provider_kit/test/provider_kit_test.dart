import 'package:flutter_test/flutter_test.dart';
import 'package:provider_kit/provider_kit.dart';

import 'helpers/test_notifiers.dart';

ErrorInfo _mapper(Object error, StackTrace stackTrace) {
  return ErrorInfo(message: 'mapped $error', code: 'code');
}

/// Records the sources it's told about, and the errors.
class _RecordingObserver extends StateObserver {
  final List<String> events = [];

  @override
  void onCreate(StateSource<Object?> source) {
    super.onCreate(source);
    events.add('create ${source.runtimeType}');
  }

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    events.add('change ${source.runtimeType}');
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    events.add('error ${source.runtimeType} $error');
  }
}

void main() {
  setUp(ProviderKit.resetForTesting);
  tearDown(ProviderKit.resetForTesting);

  group('ProviderKit.resolveErrorInfo', () {
    test('uses error.toString() without a mapper', () {
      expect(
        ProviderKit.resolveErrorInfo(Exception('failed'), StackTrace.empty),
        const ErrorInfo(message: 'Exception: failed'),
      );
    });

    test('uses the configured mapper', () {
      ProviderKit.configure(errorInfoMapper: _mapper);

      expect(
        ProviderKit.resolveErrorInfo('boom', StackTrace.empty),
        const ErrorInfo(message: 'mapped boom', code: 'code'),
      );
    });
  });

  group('ProviderKit.configure', () {
    test('maps the errors of async states', () {
      ProviderKit.configure(errorInfoMapper: _mapper);

      final AsyncError<int> state = AsyncError<int>('boom', StackTrace.empty);

      expect(
        state.errorInfo,
        const ErrorInfo(message: 'mapped boom', code: 'code'),
      );
    });

    test('tells the observer about notifiers and mutations', () async {
      final _RecordingObserver observer = _RecordingObserver();
      ProviderKit.configure(errorInfoMapper: _mapper, observer: observer);

      final CounterNotifier counter = CounterNotifier();
      addTearDown(counter.dispose);
      counter.increment();

      final Mutation<void> mutation = Mutation<void>();
      addTearDown(mutation.dispose);
      final MutationResult<void> result = await mutation.run(
        () async => throw 'failed',
      );

      expect(observer.events, [
        'create CounterNotifier',
        'change CounterNotifier',
        'create Mutation<void>',
        // Loading, then the error state, then the error itself.
        'change Mutation<void>',
        'change Mutation<void>',
        'error Mutation<void> failed',
      ]);
      expect(
        result,
        isA<MutationErrored<void>>().having(
          (errored) => errored.errorInfo.message,
          'message',
          'mapped failed',
        ),
      );
    });

    test('sets the concurrency of mutations', () {
      ProviderKit.configure(mutationConcurrency: MutationConcurrency.queue);

      final MutationGroup<int> group = MutationGroup<int>();
      addTearDown(group.dispose);

      expect(group.concurrency, MutationConcurrency.queue);
      expect(ProviderKit.defaultMutationConcurrency, MutationConcurrency.queue);
    });

    test('throws when called twice, or after ChangeNotifierKit.configure', () {
      ProviderKit.configure();

      expect(ProviderKit.configure, throwsStateError);
      expect(ChangeNotifierKit.configure, throwsStateError);

      ProviderKit.resetForTesting();
      ChangeNotifierKit.configure();

      expect(ProviderKit.configure, throwsStateError);
    });

    test('can be called again after resetForTesting', () {
      ProviderKit.configure(mutationConcurrency: MutationConcurrency.queue);
      ProviderKit.resetForTesting();

      expect(
        ProviderKit.defaultMutationConcurrency,
        MutationConcurrency.parallel,
      );
      expect(
        AsyncError<int>('boom', StackTrace.empty).errorInfo.message,
        'boom',
      );

      ProviderKit.configure(errorInfoMapper: _mapper);

      expect(
        AsyncError<int>('boom', StackTrace.empty).errorInfo.message,
        'mapped boom',
      );
    });
  });
}
