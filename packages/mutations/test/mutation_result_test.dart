import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

import 'support/mutation_fixtures.dart';
import 'support/test_error.dart';

void main() {
  const TestError error = TestError('Failed.');
  final StackTrace stackTrace = StackTrace.current;

  late final MutationResult<int> succeeded;
  late final MutationResult<int> errored;
  late final MutationResult<int> ignored;

  setUpAll(() async {
    succeeded = await succeededResult<int>(42);
    errored = await erroredResult<int>(error, stackTrace);
    ignored = await ignoredResult<int>(MutationIgnoreReason.busy);
  });

  List<MutationResult<int>> allResults() => <MutationResult<int>>[
    succeeded,
    errored,
    ignored,
  ];

  group('MutationResult', () {
    test('errored results keep the error, its stack trace and info', () {
      final MutationErrored<int> result = errored as MutationErrored<int>;

      expect(result.error, same(error));
      expect(result.stackTrace, same(stackTrace));
      expect(result.errorInfo, ErrorInfo(message: error.toString()));
      expect(result.message, error.toString());
    });

    test('succeeded results keep nullable data', () async {
      final MutationResult<int?> result = await succeededResult<int?>(null);

      expect((result as MutationSucceeded<int?>).data, isNull);
    });

    test('ignored results exist for every reason', () async {
      for (final MutationIgnoreReason reason in MutationIgnoreReason.values) {
        expectIgnored(await ignoredResult<int>(reason), reason);
      }
    });

    group('when', () {
      test('calls the callback of each outcome with its values', () {
        final List<Object> results = <Object>[
          for (final MutationResult<int> result in allResults())
            result.when<Object>(
              succeeded: (int data) => data,
              errored: (
                ErrorInfo errorInfo,
                Object error,
                StackTrace stackTrace,
              ) => <Object>[errorInfo, error, stackTrace],
              ignored: (MutationIgnoreReason reason) => reason,
            ),
        ];

        expect(results, <Object>[
          42,
          <Object>[ErrorInfo(message: error.toString()), error, stackTrace],
          MutationIgnoreReason.busy,
        ]);
      });
    });

    group('maybeWhen', () {
      test('calls the matching callback', () {
        expect(
          succeeded.maybeWhen(succeeded: (int data) => data, orElse: () => 0),
          42,
        );
        expect(
          errored.maybeWhen(
            errored: (
              ErrorInfo errorInfo,
              Object error,
              StackTrace stackTrace,
            ) => error,
            orElse: () => 'else',
          ),
          same(error),
        );
        expect(
          ignored.maybeWhen(
            ignored: (MutationIgnoreReason reason) => reason,
            orElse: () => null,
          ),
          MutationIgnoreReason.busy,
        );
      });

      test('calls orElse when the matching callback is missing', () {
        for (final MutationResult<int> result in allResults()) {
          expect(result.maybeWhen(orElse: () => 'else'), 'else');
        }
      });
    });

    group('whenOrNull', () {
      test('calls the matching callback', () {
        expect(succeeded.whenOrNull(succeeded: (int data) => data), 42);
        expect(
          errored.whenOrNull(
            errored: (
              ErrorInfo errorInfo,
              Object error,
              StackTrace stackTrace,
            ) => stackTrace,
          ),
          same(stackTrace),
        );
        expect(
          ignored.whenOrNull(ignored: (MutationIgnoreReason reason) => reason),
          MutationIgnoreReason.busy,
        );
      });

      test('returns null when the matching callback is missing', () {
        for (final MutationResult<int> result in allResults()) {
          expect(result.whenOrNull<String>(), isNull);
        }
      });
    });

    group('map', () {
      test('calls the callback of each outcome with the result', () {
        final List<MutationResult<int>> received = <MutationResult<int>>[
          for (final MutationResult<int> result in allResults())
            result.map<MutationResult<int>>(
              succeeded: (MutationSucceeded<int> succeeded) => succeeded,
              errored: (MutationErrored<int> errored) => errored,
              ignored: (MutationIgnored<int> ignored) => ignored,
            ),
        ];

        expect(received, <Matcher>[
          same(succeeded),
          same(errored),
          same(ignored),
        ]);
      });
    });

    group('maybeMap', () {
      test('calls the matching callback with the result', () {
        Object? orElse() => null;

        expect(
          succeeded.maybeMap(
            succeeded: (MutationSucceeded<int> succeeded) => succeeded,
            orElse: orElse,
          ),
          same(succeeded),
        );
        expect(
          errored.maybeMap(
            errored: (MutationErrored<int> errored) => errored,
            orElse: orElse,
          ),
          same(errored),
        );
        expect(
          ignored.maybeMap(
            ignored: (MutationIgnored<int> ignored) => ignored,
            orElse: orElse,
          ),
          same(ignored),
        );
      });

      test('calls orElse when the matching callback is missing', () {
        for (final MutationResult<int> result in allResults()) {
          expect(result.maybeMap(orElse: () => 'else'), 'else');
        }
      });
    });

    group('mapOrNull', () {
      test('calls the matching callback with the result', () {
        expect(
          succeeded.mapOrNull(
            succeeded: (MutationSucceeded<int> succeeded) => succeeded,
          ),
          same(succeeded),
        );
        expect(
          errored.mapOrNull(errored: (MutationErrored<int> errored) => errored),
          same(errored),
        );
        expect(
          ignored.mapOrNull(ignored: (MutationIgnored<int> ignored) => ignored),
          same(ignored),
        );
      });

      test('returns null when the matching callback is missing', () {
        for (final MutationResult<int> result in allResults()) {
          expect(result.mapOrNull<String>(), isNull);
        }
      });
    });

    test('flags match the outcome', () {
      expect(
        <List<bool>>[
          for (final MutationResult<int> result in allResults())
            <bool>[result.isSucceeded, result.isErrored, result.isIgnored],
        ],
        <List<bool>>[
          <bool>[true, false, false],
          <bool>[false, true, false],
          <bool>[false, false, true],
        ],
      );
    });

    group('equality', () {
      test('succeeded results are equal by data', () async {
        final MutationResult<int> equal = await succeededResult<int>(42);

        expect(equal, succeeded);
        expect(equal.hashCode, succeeded.hashCode);
        expect(await succeededResult<int>(7), isNot(succeeded));
      });

      test(
        'errored results are equal by error, stack trace and info',
        () async {
          final MutationResult<int> equal = await erroredResult<int>(
            error,
            stackTrace,
          );

          expect(equal, errored);
          expect(equal.hashCode, errored.hashCode);
          expect(
            await erroredResult<int>(const TestError('Other.'), stackTrace),
            isNot(errored),
          );
          expect(
            await erroredResult<int>(error, StackTrace.current),
            isNot(errored),
          );
        },
      );

      test('errored results with different info are not equal', () async {
        configureMutations(
          errorInfoMapper: (_, _) => const ErrorInfo(message: 'Mapped.'),
        );
        addTearDown(resetMutationsForTesting);

        expect(await erroredResult<int>(error, stackTrace), isNot(errored));
      });

      test('ignored results are equal by reason', () async {
        final MutationResult<int> equal = await ignoredResult<int>(
          MutationIgnoreReason.busy,
        );

        expect(equal, ignored);
        expect(equal.hashCode, ignored.hashCode);
        expect(
          await ignoredResult<int>(MutationIgnoreReason.reset),
          isNot(ignored),
        );
      });

      test('results of different types are not equal', () async {
        expect(await succeededResult<num>(42), isNot(succeeded));
        expect(await erroredResult<String>(error, stackTrace), isNot(errored));
        expect(
          await ignoredResult<String>(MutationIgnoreReason.busy),
          isNot(ignored),
        );
      });
    });

    test('toString describes the outcome', () {
      expect(succeeded.toString(), 'MutationSucceeded { data: 42 }');
      expect(
        errored.toString(),
        'MutationErrored { errorInfo: ${ErrorInfo(message: error.toString())}, '
        'error: $error, stackTrace: $stackTrace }',
      );
      expect(
        ignored.toString(),
        'MutationIgnored { reason: MutationIgnoreReason.busy }',
      );
    });
  });
}
