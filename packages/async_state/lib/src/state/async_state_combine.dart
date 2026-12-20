import 'package:async_state/src/state/async_state.dart';
import 'package:async_state/src/state/async_state_configuration.dart';
import 'package:async_state/src/state/internal/combine_async_states.dart';

/// Combines a record of two [AsyncState]s into one.
///
/// {@template async_state.combine.usage}
/// Combine states to handle them as one, for example the states of several
/// tasks shown on the same screen:
///
/// ```dart
/// final AsyncState<(List<Movie>, Profile)> dashboard =
///     (moviesState, profileState).combine();
///
/// final String text = switch (dashboard) {
///   AsyncInitial() || AsyncLoading() => 'Loading',
///   AsyncError(:final ErrorInfo errorInfo) => errorInfo.message,
///   AsyncData(data: (final List<Movie> movies, final Profile profile)) =>
///     '${movies.length} movies for ${profile.name}',
/// };
/// ```
///
/// Use [combineInto] to combine the data into your own type instead:
///
/// ```dart
/// final AsyncState<Dashboard> dashboard =
///     (moviesState, profileState).combineInto(Dashboard.new);
/// ```
///
/// Combining stores nothing and listens to nothing. Combine again whenever
/// the states change, for example in a getter.
/// {@endtemplate}
extension AsyncStateRecord2<T1, T2> on (AsyncState<T1>, AsyncState<T2>) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@template async_state.combine.rules}
  /// The combined state is the first of these that applies:
  ///
  /// 1. [AsyncError] when any state is an error. It has the error, stack
  ///    trace, and error information of the first error, and an
  ///    [AsyncError.onRetry] that retries every error.
  /// 2. [AsyncInitial] when any state is initial.
  /// 3. [AsyncLoading] when any state is loading. It has the message of the
  ///    first loading state, and the average progress of the loading states
  ///    that report one.
  /// 4. [AsyncData] when every state has data.
  ///
  /// The combined [AsyncError.onRetry] calls each distinct retry callback of
  /// the errors once, in order, and is `null` when no error can be retried.
  /// If a callback throws, the others still run, and the first error is
  /// rethrown.
  /// {@endtemplate}
  ///
  /// {@template async_state.combine.equality}
  /// Combining equal states gives equal results, provided the combined data
  /// compare equal, so combined states can be compared to skip unnecessary
  /// work. The exception is an error combined from two or more different
  /// retry callbacks: each combination creates a new [AsyncError.onRetry],
  /// so those errors compare unequal.
  /// {@endtemplate}
  AsyncState<(T1, T2)> combine() {
    return combineInto<(T1, T2)>((T1 a, T2 b) => (a, b));
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@template async_state.combine.combiner}
  /// [combiner] is called only when every state has data, and receives their
  /// data in order. If it throws, the combined state is an [AsyncError] with
  /// that error and no [AsyncError.onRetry]. Its error information comes from
  /// the mapper configured through [configureAsyncState].
  /// {@endtemplate}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(R Function(T1, T2) combiner) {
    return combineAsyncStates<R>(<AsyncState<Object?>>[
      $1,
      $2,
    ], () => combiner($1.data, $2.data));
  }
}

/// Combines a record of three [AsyncState]s into one.
///
/// {@macro async_state.combine.usage}
extension AsyncStateRecord3<T1, T2, T3>
    on (AsyncState<T1>, AsyncState<T2>, AsyncState<T3>) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<(T1, T2, T3)> combine() {
    return combineInto<(T1, T2, T3)>((T1 a, T2 b, T3 c) => (a, b, c));
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(R Function(T1, T2, T3) combiner) {
    return combineAsyncStates<R>(<AsyncState<Object?>>[
      $1,
      $2,
      $3,
    ], () => combiner($1.data, $2.data, $3.data));
  }
}

/// Combines a record of four [AsyncState]s into one.
///
/// {@macro async_state.combine.usage}
extension AsyncStateRecord4<T1, T2, T3, T4>
    on (AsyncState<T1>, AsyncState<T2>, AsyncState<T3>, AsyncState<T4>) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<(T1, T2, T3, T4)> combine() {
    return combineInto<(T1, T2, T3, T4)>(
      (T1 a, T2 b, T3 c, T4 d) => (a, b, c, d),
    );
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(R Function(T1, T2, T3, T4) combiner) {
    return combineAsyncStates<R>(<AsyncState<Object?>>[
      $1,
      $2,
      $3,
      $4,
    ], () => combiner($1.data, $2.data, $3.data, $4.data));
  }
}

/// Combines a record of five [AsyncState]s into one.
///
/// {@macro async_state.combine.usage}
extension AsyncStateRecord5<T1, T2, T3, T4, T5>
    on
        (
          AsyncState<T1>,
          AsyncState<T2>,
          AsyncState<T3>,
          AsyncState<T4>,
          AsyncState<T5>,
        ) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<(T1, T2, T3, T4, T5)> combine() {
    return combineInto<(T1, T2, T3, T4, T5)>(
      (T1 a, T2 b, T3 c, T4 d, T5 e) => (a, b, c, d, e),
    );
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(R Function(T1, T2, T3, T4, T5) combiner) {
    return combineAsyncStates<R>(<AsyncState<Object?>>[
      $1,
      $2,
      $3,
      $4,
      $5,
    ], () => combiner($1.data, $2.data, $3.data, $4.data, $5.data));
  }
}

/// Combines a record of six [AsyncState]s into one.
///
/// {@macro async_state.combine.usage}
extension AsyncStateRecord6<T1, T2, T3, T4, T5, T6>
    on
        (
          AsyncState<T1>,
          AsyncState<T2>,
          AsyncState<T3>,
          AsyncState<T4>,
          AsyncState<T5>,
          AsyncState<T6>,
        ) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<(T1, T2, T3, T4, T5, T6)> combine() {
    return combineInto<(T1, T2, T3, T4, T5, T6)>(
      (T1 a, T2 b, T3 c, T4 d, T5 e, T6 f) => (a, b, c, d, e, f),
    );
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(R Function(T1, T2, T3, T4, T5, T6) combiner) {
    return combineAsyncStates<R>(<AsyncState<Object?>>[
      $1,
      $2,
      $3,
      $4,
      $5,
      $6,
    ], () => combiner($1.data, $2.data, $3.data, $4.data, $5.data, $6.data));
  }
}

/// Combines a record of seven [AsyncState]s into one.
///
/// {@macro async_state.combine.usage}
extension AsyncStateRecord7<T1, T2, T3, T4, T5, T6, T7>
    on
        (
          AsyncState<T1>,
          AsyncState<T2>,
          AsyncState<T3>,
          AsyncState<T4>,
          AsyncState<T5>,
          AsyncState<T6>,
          AsyncState<T7>,
        ) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<(T1, T2, T3, T4, T5, T6, T7)> combine() {
    return combineInto<(T1, T2, T3, T4, T5, T6, T7)>(
      (T1 a, T2 b, T3 c, T4 d, T5 e, T6 f, T7 g) => (a, b, c, d, e, f, g),
    );
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(
    R Function(T1, T2, T3, T4, T5, T6, T7) combiner,
  ) {
    return combineAsyncStates<R>(
      <AsyncState<Object?>>[$1, $2, $3, $4, $5, $6, $7],
      () => combiner(
        $1.data,
        $2.data,
        $3.data,
        $4.data,
        $5.data,
        $6.data,
        $7.data,
      ),
    );
  }
}

/// Combines a record of eight [AsyncState]s into one.
///
/// {@macro async_state.combine.usage}
extension AsyncStateRecord8<T1, T2, T3, T4, T5, T6, T7, T8>
    on
        (
          AsyncState<T1>,
          AsyncState<T2>,
          AsyncState<T3>,
          AsyncState<T4>,
          AsyncState<T5>,
          AsyncState<T6>,
          AsyncState<T7>,
          AsyncState<T8>,
        ) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<(T1, T2, T3, T4, T5, T6, T7, T8)> combine() {
    return combineInto<(T1, T2, T3, T4, T5, T6, T7, T8)>(
      (T1 a, T2 b, T3 c, T4 d, T5 e, T6 f, T7 g, T8 h) =>
          (a, b, c, d, e, f, g, h),
    );
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(
    R Function(T1, T2, T3, T4, T5, T6, T7, T8) combiner,
  ) {
    return combineAsyncStates<R>(
      <AsyncState<Object?>>[$1, $2, $3, $4, $5, $6, $7, $8],
      () => combiner(
        $1.data,
        $2.data,
        $3.data,
        $4.data,
        $5.data,
        $6.data,
        $7.data,
        $8.data,
      ),
    );
  }
}

/// Combines a record of nine [AsyncState]s into one.
///
/// {@macro async_state.combine.usage}
extension AsyncStateRecord9<T1, T2, T3, T4, T5, T6, T7, T8, T9>
    on
        (
          AsyncState<T1>,
          AsyncState<T2>,
          AsyncState<T3>,
          AsyncState<T4>,
          AsyncState<T5>,
          AsyncState<T6>,
          AsyncState<T7>,
          AsyncState<T8>,
          AsyncState<T9>,
        ) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<(T1, T2, T3, T4, T5, T6, T7, T8, T9)> combine() {
    return combineInto<(T1, T2, T3, T4, T5, T6, T7, T8, T9)>(
      (T1 a, T2 b, T3 c, T4 d, T5 e, T6 f, T7 g, T8 h, T9 i) =>
          (a, b, c, d, e, f, g, h, i),
    );
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(
    R Function(T1, T2, T3, T4, T5, T6, T7, T8, T9) combiner,
  ) {
    return combineAsyncStates<R>(
      <AsyncState<Object?>>[$1, $2, $3, $4, $5, $6, $7, $8, $9],
      () => combiner(
        $1.data,
        $2.data,
        $3.data,
        $4.data,
        $5.data,
        $6.data,
        $7.data,
        $8.data,
        $9.data,
      ),
    );
  }
}

/// Combines a record of ten [AsyncState]s into one.
///
/// {@macro async_state.combine.usage}
extension AsyncStateRecord10<T1, T2, T3, T4, T5, T6, T7, T8, T9, T10>
    on
        (
          AsyncState<T1>,
          AsyncState<T2>,
          AsyncState<T3>,
          AsyncState<T4>,
          AsyncState<T5>,
          AsyncState<T6>,
          AsyncState<T7>,
          AsyncState<T8>,
          AsyncState<T9>,
          AsyncState<T10>,
        ) {
  /// Combines these states into one [AsyncState] whose data is a record of
  /// their data, in order.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<(T1, T2, T3, T4, T5, T6, T7, T8, T9, T10)> combine() {
    return combineInto<(T1, T2, T3, T4, T5, T6, T7, T8, T9, T10)>(
      (T1 a, T2 b, T3 c, T4 d, T5 e, T6 f, T7 g, T8 h, T9 i, T10 j) =>
          (a, b, c, d, e, f, g, h, i, j),
    );
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// {@macro async_state.combine.equality}
  AsyncState<R> combineInto<R>(
    R Function(T1, T2, T3, T4, T5, T6, T7, T8, T9, T10) combiner,
  ) {
    return combineAsyncStates<R>(
      <AsyncState<Object?>>[$1, $2, $3, $4, $5, $6, $7, $8, $9, $10],
      () => combiner(
        $1.data,
        $2.data,
        $3.data,
        $4.data,
        $5.data,
        $6.data,
        $7.data,
        $8.data,
        $9.data,
        $10.data,
      ),
    );
  }
}

/// Combines any number of [AsyncState]s of the same type into one.
///
/// ```dart
/// final AsyncState<List<User>> members = memberStates.combine();
///
/// if (members case AsyncData(data: final List<User> users)) {
///   print('${users.length} members');
/// }
/// ```
///
/// Combining stores nothing and listens to nothing. Combine again whenever
/// the states change, for example in a getter.
extension AsyncStateIterable<T> on Iterable<AsyncState<T>> {
  /// Combines these states into one [AsyncState] whose data is a list of
  /// their data, in order.
  ///
  /// The list can't be modified. Combining no states gives an [AsyncData]
  /// with an empty list.
  ///
  /// {@macro async_state.combine.rules}
  ///
  /// Each combination creates a new list, and lists compare by identity, so
  /// two combined [AsyncData] states never compare equal. When equality
  /// matters, use [combineInto] to combine into a type that compares by
  /// value.
  AsyncState<List<T>> combine() {
    return combineInto<List<T>>((List<T> data) => data);
  }

  /// Combines these states into one [AsyncState] whose data is the value
  /// returned by [combiner].
  ///
  /// [combiner] receives the data as a list that can't be modified.
  /// Combining no states calls it with an empty list.
  ///
  /// {@macro async_state.combine.combiner}
  ///
  /// {@macro async_state.combine.rules}
  AsyncState<R> combineInto<R>(R Function(List<T> data) combiner) {
    final List<AsyncState<T>> states = toList(growable: false);

    return combineAsyncStates<R>(states, () {
      final List<T> data = <T>[
        for (final AsyncState<T> state in states) state.data,
      ];
      return combiner(List<T>.unmodifiable(data));
    });
  }
}
