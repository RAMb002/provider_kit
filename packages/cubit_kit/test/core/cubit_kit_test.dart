import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

ErrorInfo _mapper(Object error, StackTrace stackTrace) {
  return ErrorInfo(message: 'mapped $error', code: 'code');
}

/// Records the errors of mutations.
class _MutationObserver extends StateObserver {
  final List<Object> errors = [];

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    errors.add(error);
  }
}

void main() {
  setUp(CubitKit.resetForTesting);
  tearDown(CubitKit.resetForTesting);

  group('configure', () {
    test('throws when called twice', () {
      CubitKit.configure();

      expect(
        CubitKit.configure,
        throwsA(
          isStateError.having(
            (error) => error.message,
            'message',
            'CubitKit has already been configured.',
          ),
        ),
      );
    });

    test('maps the errors of AsyncError states', () {
      CubitKit.configure(errorInfoMapper: _mapper);

      final AsyncError<int> state = AsyncError('boom', StackTrace.empty);

      expect(
        state.errorInfo,
        const ErrorInfo(message: 'mapped boom', code: 'code'),
      );
    });

    test('sets the mapper, observer, and concurrency of mutations', () async {
      final _MutationObserver observer = _MutationObserver();
      CubitKit.configure(
        errorInfoMapper: _mapper,
        mutationObserver: observer,
        mutationConcurrency: MutationConcurrency.queue,
      );
      final Mutation<int> mutation = Mutation();
      addTearDown(mutation.dispose);
      final MutationGroup<int> group = MutationGroup();
      addTearDown(group.dispose);

      final MutationResult<int> result = await mutation.run(
        () async => throw 'boom',
      );

      expect(
        result,
        isA<MutationErrored<int>>().having(
          (errored) => errored.errorInfo.message,
          'message',
          'mapped boom',
        ),
      );
      expect(observer.errors, ['boom']);
      expect(group.concurrency, MutationConcurrency.queue);
    });

    test('runs mutations in parallel by default', () {
      CubitKit.configure();
      final MutationGroup<int> group = MutationGroup();
      addTearDown(group.dispose);

      expect(group.concurrency, MutationConcurrency.parallel);
    });
  });

  test('resetForTesting restores the defaults, and allows configuring '
      'again', () {
    CubitKit.configure(
      errorInfoMapper: _mapper,
      mutationConcurrency: MutationConcurrency.queue,
    );

    CubitKit.resetForTesting();
    final MutationGroup<int> group = MutationGroup();
    addTearDown(group.dispose);

    expect(
      AsyncError<int>('boom', StackTrace.empty).errorInfo,
      const ErrorInfo(message: 'boom'),
    );
    expect(group.concurrency, MutationConcurrency.parallel);
    expect(CubitKit.configure, returnsNormally);
  });
}
