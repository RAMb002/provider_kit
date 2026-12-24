import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/test_error.dart';
import '../support/test_owner.dart';

/// Tests the public `combine` and `combineInto` extensions.
///
/// The combining rules themselves are tested once, in
/// `internal/combine_async_states_test.dart`. These tests check that every
/// extension passes its states and data in order, and follows those rules.
void main() {
  final AsyncError<Object?> error = AsyncError<Object?>(
    const TestError('failed'),
    StackTrace.empty,
  );

  group('combine and combineInto', () {
    group('a record of two states', () {
      const (AsyncData<int>, AsyncData<String>) states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<(int, String)> combined = states.combine();

        expect(combined, const AsyncData<(int, String)>((1, 'b')));
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (int a, String b) => '$a$b',
        );

        expect(combined, const AsyncData<String>('1b'));
      });

      test('follows the combining rules', () {
        const (AsyncData<int>, AsyncLoading<String>) withRule = (
          AsyncData<int>(1),
          AsyncLoading<String>('loading'),
        );

        final AsyncState<(int, String)> combined = withRule.combine();

        expect(combined, const AsyncLoading<(int, String)>('loading'));
      });
    });

    group('a record of three states', () {
      const (AsyncData<int>, AsyncData<String>, AsyncData<bool>) states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
        AsyncData<bool>(true),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<(int, String, bool)> combined = states.combine();

        expect(combined, const AsyncData<(int, String, bool)>((1, 'b', true)));
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (int a, String b, bool c) => '$a$b$c',
        );

        expect(combined, const AsyncData<String>('1btrue'));
      });

      test('follows the combining rules', () {
        final (AsyncError<Object?>, AsyncData<String>, AsyncData<bool>)
        withRule = (error, AsyncData<String>('b'), AsyncData<bool>(true));

        final AsyncState<(Object?, String, bool)> combined = withRule.combine();

        expect(combined, isA<AsyncError<(Object?, String, bool)>>());
      });
    });

    group('a record of four states', () {
      const (
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
      )
      states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
        AsyncData<bool>(true),
        AsyncData<double>(4.0),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<(int, String, bool, double)> combined = states
            .combine();

        expect(
          combined,
          const AsyncData<(int, String, bool, double)>((1, 'b', true, 4.0)),
        );
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (int a, String b, bool c, double d) => '$a$b$c$d',
        );

        expect(combined, const AsyncData<String>('1btrue4.0'));
      });

      test('follows the combining rules', () {
        const (
          AsyncData<int>,
          AsyncInitial<String>,
          AsyncData<bool>,
          AsyncData<double>,
        )
        withRule = (
          AsyncData<int>(1),
          AsyncInitial<String>(),
          AsyncData<bool>(true),
          AsyncData<double>(4.0),
        );

        final AsyncState<(int, String, bool, double)> combined = withRule
            .combine();

        expect(combined, const AsyncInitial<(int, String, bool, double)>());
      });
    });

    group('a record of five states', () {
      const (
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
        AsyncData<Symbol>,
      )
      states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
        AsyncData<bool>(true),
        AsyncData<double>(4.0),
        AsyncData<Symbol>(#e),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<(int, String, bool, double, Symbol)> combined = states
            .combine();

        expect(
          combined,
          const AsyncData<(int, String, bool, double, Symbol)>((
            1,
            'b',
            true,
            4.0,
            #e,
          )),
        );
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (int a, String b, bool c, double d, Symbol e) => '$a$b$c$d$e',
        );

        expect(combined, const AsyncData<String>('1btrue4.0Symbol("e")'));
      });

      test('follows the combining rules', () {
        const (
          AsyncData<int>,
          AsyncData<String>,
          AsyncData<bool>,
          AsyncData<double>,
          AsyncLoading<Symbol>,
        )
        withRule = (
          AsyncData<int>(1),
          AsyncData<String>('b'),
          AsyncData<bool>(true),
          AsyncData<double>(4.0),
          AsyncLoading<Symbol>('loading'),
        );

        final AsyncState<(int, String, bool, double, Symbol)> combined =
            withRule.combine();

        expect(
          combined,
          const AsyncLoading<(int, String, bool, double, Symbol)>('loading'),
        );
      });
    });

    group('a record of six states', () {
      const (
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
        AsyncData<Symbol>,
        AsyncData<int>,
      )
      states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
        AsyncData<bool>(true),
        AsyncData<double>(4.0),
        AsyncData<Symbol>(#e),
        AsyncData<int>(6),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<(int, String, bool, double, Symbol, int)> combined =
            states.combine();

        expect(
          combined,
          const AsyncData<(int, String, bool, double, Symbol, int)>((
            1,
            'b',
            true,
            4.0,
            #e,
            6,
          )),
        );
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (int a, String b, bool c, double d, Symbol e, int f) =>
              '$a$b$c$d$e$f',
        );

        expect(combined, const AsyncData<String>('1btrue4.0Symbol("e")6'));
      });

      test('follows the combining rules', () {
        final (
          AsyncError<Object?>,
          AsyncData<String>,
          AsyncData<bool>,
          AsyncData<double>,
          AsyncData<Symbol>,
          AsyncData<int>,
        )
        withRule = (
          error,
          AsyncData<String>('b'),
          AsyncData<bool>(true),
          AsyncData<double>(4.0),
          AsyncData<Symbol>(#e),
          AsyncData<int>(6),
        );

        final AsyncState<(Object?, String, bool, double, Symbol, int)>
        combined = withRule.combine();

        expect(
          combined,
          isA<AsyncError<(Object?, String, bool, double, Symbol, int)>>(),
        );
      });
    });

    group('a record of seven states', () {
      const (
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
        AsyncData<Symbol>,
        AsyncData<int>,
        AsyncData<String>,
      )
      states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
        AsyncData<bool>(true),
        AsyncData<double>(4.0),
        AsyncData<Symbol>(#e),
        AsyncData<int>(6),
        AsyncData<String>('g'),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<(int, String, bool, double, Symbol, int, String)>
        combined = states.combine();

        expect(
          combined,
          const AsyncData<(int, String, bool, double, Symbol, int, String)>((
            1,
            'b',
            true,
            4.0,
            #e,
            6,
            'g',
          )),
        );
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (int a, String b, bool c, double d, Symbol e, int f, String g) =>
              '$a$b$c$d$e$f$g',
        );

        expect(combined, const AsyncData<String>('1btrue4.0Symbol("e")6g'));
      });

      test('follows the combining rules', () {
        const (
          AsyncData<int>,
          AsyncInitial<String>,
          AsyncData<bool>,
          AsyncData<double>,
          AsyncData<Symbol>,
          AsyncData<int>,
          AsyncData<String>,
        )
        withRule = (
          AsyncData<int>(1),
          AsyncInitial<String>(),
          AsyncData<bool>(true),
          AsyncData<double>(4.0),
          AsyncData<Symbol>(#e),
          AsyncData<int>(6),
          AsyncData<String>('g'),
        );

        final AsyncState<(int, String, bool, double, Symbol, int, String)>
        combined = withRule.combine();

        expect(
          combined,
          const AsyncInitial<
            (int, String, bool, double, Symbol, int, String)
          >(),
        );
      });
    });

    group('a record of eight states', () {
      const (
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
        AsyncData<Symbol>,
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
      )
      states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
        AsyncData<bool>(true),
        AsyncData<double>(4.0),
        AsyncData<Symbol>(#e),
        AsyncData<int>(6),
        AsyncData<String>('g'),
        AsyncData<bool>(false),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<(int, String, bool, double, Symbol, int, String, bool)>
        combined = states.combine();

        expect(
          combined,
          const AsyncData<
            (int, String, bool, double, Symbol, int, String, bool)
          >((1, 'b', true, 4.0, #e, 6, 'g', false)),
        );
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (
            int a,
            String b,
            bool c,
            double d,
            Symbol e,
            int f,
            String g,
            bool h,
          ) => '$a$b$c$d$e$f$g$h',
        );

        expect(
          combined,
          const AsyncData<String>('1btrue4.0Symbol("e")6gfalse'),
        );
      });

      test('follows the combining rules', () {
        const (
          AsyncData<int>,
          AsyncData<String>,
          AsyncData<bool>,
          AsyncData<double>,
          AsyncData<Symbol>,
          AsyncData<int>,
          AsyncData<String>,
          AsyncLoading<bool>,
        )
        withRule = (
          AsyncData<int>(1),
          AsyncData<String>('b'),
          AsyncData<bool>(true),
          AsyncData<double>(4.0),
          AsyncData<Symbol>(#e),
          AsyncData<int>(6),
          AsyncData<String>('g'),
          AsyncLoading<bool>('loading'),
        );

        final AsyncState<(int, String, bool, double, Symbol, int, String, bool)>
        combined = withRule.combine();

        expect(
          combined,
          const AsyncLoading<
            (int, String, bool, double, Symbol, int, String, bool)
          >('loading'),
        );
      });
    });

    group('a record of nine states', () {
      const (
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
        AsyncData<Symbol>,
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
      )
      states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
        AsyncData<bool>(true),
        AsyncData<double>(4.0),
        AsyncData<Symbol>(#e),
        AsyncData<int>(6),
        AsyncData<String>('g'),
        AsyncData<bool>(false),
        AsyncData<double>(9.0),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<
          (int, String, bool, double, Symbol, int, String, bool, double)
        >
        combined = states.combine();

        expect(
          combined,
          const AsyncData<
            (int, String, bool, double, Symbol, int, String, bool, double)
          >((1, 'b', true, 4.0, #e, 6, 'g', false, 9.0)),
        );
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (
            int a,
            String b,
            bool c,
            double d,
            Symbol e,
            int f,
            String g,
            bool h,
            double i,
          ) => '$a$b$c$d$e$f$g$h$i',
        );

        expect(
          combined,
          const AsyncData<String>('1btrue4.0Symbol("e")6gfalse9.0'),
        );
      });

      test('follows the combining rules', () {
        final (
          AsyncError<Object?>,
          AsyncData<String>,
          AsyncData<bool>,
          AsyncData<double>,
          AsyncData<Symbol>,
          AsyncData<int>,
          AsyncData<String>,
          AsyncData<bool>,
          AsyncData<double>,
        )
        withRule = (
          error,
          AsyncData<String>('b'),
          AsyncData<bool>(true),
          AsyncData<double>(4.0),
          AsyncData<Symbol>(#e),
          AsyncData<int>(6),
          AsyncData<String>('g'),
          AsyncData<bool>(false),
          AsyncData<double>(9.0),
        );

        final AsyncState<
          (Object?, String, bool, double, Symbol, int, String, bool, double)
        >
        combined = withRule.combine();

        expect(
          combined,
          isA<
            AsyncError<
              (Object?, String, bool, double, Symbol, int, String, bool, double)
            >
          >(),
        );
      });
    });

    group('a record of ten states', () {
      const (
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
        AsyncData<Symbol>,
        AsyncData<int>,
        AsyncData<String>,
        AsyncData<bool>,
        AsyncData<double>,
        AsyncData<Symbol>,
      )
      states = (
        AsyncData<int>(1),
        AsyncData<String>('b'),
        AsyncData<bool>(true),
        AsyncData<double>(4.0),
        AsyncData<Symbol>(#e),
        AsyncData<int>(6),
        AsyncData<String>('g'),
        AsyncData<bool>(false),
        AsyncData<double>(9.0),
        AsyncData<Symbol>(#j),
      );

      test('combine gives their data as a record, in order', () {
        final AsyncState<
          (int, String, bool, double, Symbol, int, String, bool, double, Symbol)
        >
        combined = states.combine();

        expect(
          combined,
          const AsyncData<
            (
              int,
              String,
              bool,
              double,
              Symbol,
              int,
              String,
              bool,
              double,
              Symbol,
            )
          >((1, 'b', true, 4.0, #e, 6, 'g', false, 9.0, #j)),
        );
      });

      test('combineInto passes their data in order', () {
        final AsyncState<String> combined = states.combineInto(
          (
            int a,
            String b,
            bool c,
            double d,
            Symbol e,
            int f,
            String g,
            bool h,
            double i,
            Symbol j,
          ) => '$a$b$c$d$e$f$g$h$i$j',
        );

        expect(
          combined,
          const AsyncData<String>('1btrue4.0Symbol("e")6gfalse9.0Symbol("j")'),
        );
      });

      test('follows the combining rules', () {
        const (
          AsyncData<int>,
          AsyncInitial<String>,
          AsyncData<bool>,
          AsyncData<double>,
          AsyncData<Symbol>,
          AsyncData<int>,
          AsyncData<String>,
          AsyncData<bool>,
          AsyncData<double>,
          AsyncData<Symbol>,
        )
        withRule = (
          AsyncData<int>(1),
          AsyncInitial<String>(),
          AsyncData<bool>(true),
          AsyncData<double>(4.0),
          AsyncData<Symbol>(#e),
          AsyncData<int>(6),
          AsyncData<String>('g'),
          AsyncData<bool>(false),
          AsyncData<double>(9.0),
          AsyncData<Symbol>(#j),
        );

        final AsyncState<
          (int, String, bool, double, Symbol, int, String, bool, double, Symbol)
        >
        combined = withRule.combine();

        expect(
          combined,
          const AsyncInitial<
            (
              int,
              String,
              bool,
              double,
              Symbol,
              int,
              String,
              bool,
              double,
              Symbol,
            )
          >(),
        );
      });
    });

    group('a list of states', () {
      test('combine gives their data as a list, in order', () {
        final List<AsyncState<int>> states = <AsyncState<int>>[
          const AsyncData<int>(1),
          const AsyncData<int>(2),
        ];

        final AsyncState<List<int>> combined = states.combine();

        expect(combined.data, <int>[1, 2]);
      });

      test('the list of data cannot be modified', () {
        final AsyncState<List<int>> combined = <AsyncState<int>>[
          const AsyncData<int>(1),
        ].combine();

        expect(() => combined.data.add(2), throwsUnsupportedError);
      });

      test('combining no states gives an empty list of data', () {
        final AsyncState<List<int>> combined = <AsyncState<int>>[].combine();

        expect(combined, isA<AsyncData<List<int>>>());
        expect(combined.data, isEmpty);
      });

      test('combineInto passes their data as a list', () {
        final List<AsyncState<int>> states = <AsyncState<int>>[
          const AsyncData<int>(1),
          const AsyncData<int>(2),
        ];

        final AsyncState<int> combined = states.combineInto(
          (List<int> data) => data.reduce((int sum, int value) => sum + value),
        );

        expect(combined, const AsyncData<int>(3));
      });

      test('reads each state of a lazy iterable once', () {
        int reads = 0;
        final Iterable<AsyncState<int>> states = <int>[1, 2].map((int value) {
          reads++;
          return AsyncData<int>(value);
        });

        states.combine();

        expect(reads, 2);
      });

      test('follows the combining rules', () {
        final List<AsyncState<int>> states = <AsyncState<int>>[
          const AsyncData<int>(1),
          const AsyncLoading<int>('loading'),
        ];

        final AsyncState<List<int>> combined = states.combine();

        expect(combined, const AsyncLoading<List<int>>('loading'));
      });
    });

    group('with task states', () {
      late List<FutureTask<int>> tasks;

      /// A task whose builds fail while [failing] is `true`, counting them.
      ({TestOwner<int> owner, List<int> builds}) createTask({
        required bool Function() failing,
      }) {
        final TestOwner<int> owner = TestOwner<int>(const AsyncLoading<int>());
        final List<int> builds = <int>[];

        tasks.add(
          FutureTask<int>(
            build: () async {
              builds.add(builds.length + 1);
              if (failing()) throw const TestError('failed');
              return builds.length;
            },
            getState: owner.getState,
            setState: owner.setState,
          )..startBuild(),
        );

        return (owner: owner, builds: builds);
      }

      setUp(() => tasks = <FutureTask<int>>[]);

      tearDown(() {
        for (final FutureTask<int> task in tasks) {
          task.dispose();
        }
      });

      test('retrying the combined error refreshes every failed task', () async {
        bool failing = true;
        final ({TestOwner<int> owner, List<int> builds}) first = createTask(
          failing: () => failing,
        );
        final ({TestOwner<int> owner, List<int> builds}) second = createTask(
          failing: () => failing,
        );
        final ({TestOwner<int> owner, List<int> builds}) working = createTask(
          failing: () => false,
        );
        await pumpEventQueue();

        final AsyncState<(int, int, int)> combined = (
          first.owner.state,
          second.owner.state,
          working.owner.state,
        ).combine();
        failing = false;
        (combined as AsyncError<(int, int, int)>).onRetry!();
        await pumpEventQueue();

        final AsyncState<(int, int, int)> recovered = (
          first.owner.state,
          second.owner.state,
          working.owner.state,
        ).combine();

        expect(first.builds, <int>[1, 2]);
        expect(second.builds, <int>[1, 2]);
        expect(working.builds, <int>[1]);
        expect(recovered, const AsyncData<(int, int, int)>((2, 2, 1)));
      });

      test(
        'combining the same task error again gives an equal state',
        () async {
          final ({TestOwner<int> owner, List<int> builds}) failed = createTask(
            failing: () => true,
          );
          final ({TestOwner<int> owner, List<int> builds}) working = createTask(
            failing: () => false,
          );
          await pumpEventQueue();

          AsyncState<(int, int)> combine() {
            return (failed.owner.state, working.owner.state).combine();
          }

          expect(combine(), isA<AsyncError<(int, int)>>());
          expect(combine(), combine());
        },
      );
    });
  });
}
