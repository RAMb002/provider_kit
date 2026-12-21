import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/spy_observer.dart';

ErrorInfo _mapper(Object error, StackTrace stackTrace) {
  return ErrorInfo(message: 'mapped $error', code: 'code');
}

void main() {
  setUp(ChangeNotifierKit.resetForTesting);
  tearDown(ChangeNotifierKit.resetForTesting);

  group('configure', () {
    test('throws when called twice', () {
      ChangeNotifierKit.configure();

      expect(ChangeNotifierKit.configure, throwsStateError);
    });

    test('maps the errors of AsyncError states', () {
      ChangeNotifierKit.configure(errorInfoMapper: _mapper);

      final AsyncError<int> state = AsyncError<int>('boom', StackTrace.empty);

      expect(
        state.errorInfo,
        const ErrorInfo(message: 'mapped boom', code: 'code'),
      );
    });

    test(
      'configures mutations with the mapper, observer, and concurrency',
      () async {
        final SpyObserver observer = SpyObserver();
        ChangeNotifierKit.configure(
          errorInfoMapper: _mapper,
          observer: observer,
          mutationConcurrency: MutationConcurrency.queue,
        );
        final Mutation<int> mutation = Mutation<int>();
        addTearDown(mutation.dispose);
        final MutationGroup<int> group = MutationGroup<int>();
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
        expect(observer.valuesOf('error'), <Object?>['boom']);
        expect(group.concurrency, MutationConcurrency.queue);
        expect(
          ChangeNotifierKit.defaultMutationConcurrency,
          MutationConcurrency.queue,
        );
      },
    );
  });

  group('resolveErrorInfo', () {
    test('uses error.toString() without a mapper', () {
      final ErrorInfo info = ChangeNotifierKit.resolveErrorInfo(
        Exception('failed'),
        StackTrace.empty,
      );

      expect(info, const ErrorInfo(message: 'Exception: failed'));
    });

    test('uses the configured mapper', () {
      ChangeNotifierKit.configure(errorInfoMapper: _mapper);

      final ErrorInfo info = ChangeNotifierKit.resolveErrorInfo(
        'boom',
        StackTrace.empty,
      );

      expect(info, const ErrorInfo(message: 'mapped boom', code: 'code'));
    });

    test('falls back to the default and reports a failing mapper', () {
      final StateError mapperError = StateError('mapper failed');
      ChangeNotifierKit.configure(
        errorInfoMapper: (error, stackTrace) => throw mapperError,
      );
      final List<Object> reported = <Object>[];

      final ErrorInfo? info = runZonedGuarded(
        () => ChangeNotifierKit.resolveErrorInfo('boom', StackTrace.empty),
        (error, stackTrace) => reported.add(error),
      );

      expect(info, const ErrorInfo(message: 'boom'));
      expect(reported, <Object>[mapperError]);
    });
  });

  group('defaultMutationConcurrency', () {
    test('is parallel by default', () {
      expect(
        ChangeNotifierKit.defaultMutationConcurrency,
        MutationConcurrency.parallel,
      );
    });
  });

  group('resetForTesting', () {
    test('restores every default and allows configuring again', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(
        errorInfoMapper: _mapper,
        observer: observer,
        mutationConcurrency: MutationConcurrency.queue,
      );

      ChangeNotifierKit.resetForTesting();
      final MutationGroup<int> group = MutationGroup<int>();
      addTearDown(group.dispose);

      expect(
        ChangeNotifierKit.resolveErrorInfo('boom', StackTrace.empty),
        const ErrorInfo(message: 'boom'),
      );
      expect(
        AsyncError<int>('boom', StackTrace.empty).errorInfo,
        const ErrorInfo(message: 'boom'),
      );
      expect(group.concurrency, MutationConcurrency.parallel);
      expect(
        ChangeNotifierKit.defaultMutationConcurrency,
        MutationConcurrency.parallel,
      );
      expect(ChangeNotifierKit.configure, returnsNormally);
    });
  });
}
