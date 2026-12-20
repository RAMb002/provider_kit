import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:mutations/src/mutations_configuration.dart'
    show defaultMutationConcurrency, mutationObserver, resolveMutationErrorInfo;
import 'package:test/test.dart';

void main() {
  final StateError error = StateError('Request failed.');
  final StackTrace stackTrace = StackTrace.current;

  tearDown(resetMutationsForTesting);

  group('configureMutations', () {
    test('uses no observer, parallel, and the error string when not '
        'configured', () {
      expect(mutationObserver, isNull);
      expect(defaultMutationConcurrency, MutationConcurrency.parallel);
      expect(
        resolveMutationErrorInfo(error, stackTrace),
        ErrorInfo(message: error.toString()),
      );
    });

    test('keeps the defaults when configured without arguments', () {
      configureMutations();

      expect(mutationObserver, isNull);
      expect(defaultMutationConcurrency, MutationConcurrency.parallel);
      expect(
        resolveMutationErrorInfo(error, stackTrace),
        ErrorInfo(message: error.toString()),
      );
    });

    test('sets the observer', () {
      const _Observer observer = _Observer();

      configureMutations(observer: observer);

      expect(mutationObserver, same(observer));
    });

    test('sets the default concurrency', () {
      configureMutations(concurrency: MutationConcurrency.queue);

      expect(defaultMutationConcurrency, MutationConcurrency.queue);
    });

    test('passes the original error and stack trace to the mapper', () {
      Object? receivedError;
      StackTrace? receivedStackTrace;
      configureMutations(
        errorInfoMapper: (Object error, StackTrace stackTrace) {
          receivedError = error;
          receivedStackTrace = stackTrace;
          return const ErrorInfo(message: 'Mapped.', code: 'mapped');
        },
      );

      expect(
        resolveMutationErrorInfo(error, stackTrace),
        const ErrorInfo(message: 'Mapped.', code: 'mapped'),
      );
      expect(receivedError, same(error));
      expect(receivedStackTrace, same(stackTrace));
    });

    test('accepts a callable mapper class', () {
      // Mirrors a common application setup that relies on a call method.
      // ignore: implicit_call_tearoffs
      configureMutations(errorInfoMapper: _AppErrorInfoMapper());

      expect(
        resolveMutationErrorInfo(error, stackTrace),
        const ErrorInfo(message: 'Application error.', code: 'app'),
      );
    });

    test('throws a StateError when called more than once', () {
      configureMutations();

      expect(
        configureMutations,
        throwsA(
          isA<StateError>().having(
            (StateError error) => error.message,
            'message',
            'Mutations have already been configured.',
          ),
        ),
      );
    });

    test('keeps the first configuration after a rejected call', () {
      configureMutations(
        concurrency: MutationConcurrency.queue,
        errorInfoMapper: (_, _) => const ErrorInfo(message: 'First.'),
      );

      expect(
        () => configureMutations(
          concurrency: MutationConcurrency.latestOnly,
          errorInfoMapper: (_, _) => const ErrorInfo(message: 'Second.'),
        ),
        throwsStateError,
      );
      expect(defaultMutationConcurrency, MutationConcurrency.queue);
      expect(resolveMutationErrorInfo(error, stackTrace).message, 'First.');
    });

    test('does not change existing mutations and groups', () async {
      final Mutation<int> mutation = Mutation<int>();
      final MutationGroup<int> group = MutationGroup<int>();
      addTearDown(mutation.dispose);
      addTearDown(group.dispose);

      configureMutations(concurrency: MutationConcurrency.ignoreIfBusy);

      final Completer<int> active = Completer<int>();
      final Future<MutationResult<int>> activeRun = mutation.run(
        () => active.future,
      );

      expect(await mutation.run(() async => 2), isA<MutationSucceeded<int>>());
      expect(group.concurrency, MutationConcurrency.parallel);

      active.complete(1);
      await activeRun;
    });
  });

  group('resetMutationsForTesting', () {
    test('restores the defaults', () {
      configureMutations(
        observer: const _Observer(),
        errorInfoMapper: (_, _) => const ErrorInfo(message: 'Mapped.'),
        concurrency: MutationConcurrency.queue,
      );

      resetMutationsForTesting();

      expect(mutationObserver, isNull);
      expect(defaultMutationConcurrency, MutationConcurrency.parallel);
      expect(
        resolveMutationErrorInfo(error, stackTrace).message,
        error.toString(),
      );
    });

    test('allows configuring again', () {
      configureMutations();

      resetMutationsForTesting();

      expect(configureMutations, returnsNormally);
    });
  });

  group('resolveMutationErrorInfo', () {
    test('falls back to the error string and reports a failing mapper', () {
      final List<Object> reported = <Object>[];
      final Exception mapperError = Exception('Mapper failed.');
      configureMutations(errorInfoMapper: (_, _) => throw mapperError);

      final ErrorInfo? info = runZonedGuarded(
        () => resolveMutationErrorInfo(error, stackTrace),
        (Object error, _) => reported.add(error),
      );

      expect(info, ErrorInfo(message: error.toString()));
      expect(reported, <Object>[same(mapperError)]);
    });
  });
}

final class _AppErrorInfoMapper {
  ErrorInfo call(Object error, StackTrace stackTrace) {
    return const ErrorInfo(message: 'Application error.', code: 'app');
  }
}

final class _Observer extends StateObserver {
  const _Observer();
}
