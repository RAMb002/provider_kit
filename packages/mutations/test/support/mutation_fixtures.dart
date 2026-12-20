import 'dart:async';

import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

/// Creates a mutation that is disposed at the end of the test.
Mutation<T> createMutation<T>({MutationConcurrency? concurrency}) {
  final Mutation<T> mutation = Mutation<T>(concurrency: concurrency);
  addTearDown(mutation.dispose);
  return mutation;
}

/// Creates a group that is disposed at the end of the test.
MutationGroup<T> createGroup<T>({
  MutationConcurrency? concurrency,
  Set<KeepAliveState> keepAliveStates = const <KeepAliveState>{},
}) {
  final MutationGroup<T> group = MutationGroup<T>(
    concurrency: concurrency,
    keepAliveStates: keepAliveStates,
  );
  addTearDown(group.dispose);
  return group;
}

/// Records every state [mutation] delivers until the end of the test.
List<MutationState<T>> recordStates<T>(Mutation<T> mutation) {
  final List<MutationState<T>> states = <MutationState<T>>[];
  final StateSubscription subscription = mutation.subscribe(states.add);
  addTearDown(subscription.cancel);
  return states;
}

/// Lets pending microtasks, such as a group's disposal check, run.
Future<void> flushMicrotasks() => Future<void>.delayed(Duration.zero);

/// Expects [result] to be ignored for [reason].
void expectIgnored<T>(MutationResult<T> result, MutationIgnoreReason reason) {
  expect(
    result,
    isA<MutationIgnored<T>>().having(
      (MutationIgnored<T> ignored) => ignored.reason,
      'reason',
      reason,
    ),
  );
}

// States and results have private constructors, so they are produced by
// real mutations.

MutationState<T> idleState<T>() => Mutation<T>().state;

MutationState<T> loadingState<T>() {
  final Mutation<T> mutation = Mutation<T>();
  unawaited(mutation.run(() => Completer<T>().future));
  return mutation.state;
}

Future<MutationState<T>> successState<T>(T data) async {
  final Mutation<T> mutation = Mutation<T>();
  await mutation.run(() async => data);
  return mutation.state;
}

Future<MutationState<T>> errorState<T>(
  Object error, [
  StackTrace? stackTrace,
]) async {
  final Mutation<T> mutation = Mutation<T>();
  await mutation.run(
    () => Future<T>.error(error, stackTrace ?? StackTrace.current),
  );
  return mutation.state;
}

Future<MutationResult<T>> succeededResult<T>(T data) {
  return Mutation<T>().run(() async => data);
}

Future<MutationResult<T>> erroredResult<T>(
  Object error, [
  StackTrace? stackTrace,
]) {
  return Mutation<T>().run(
    () => Future<T>.error(error, stackTrace ?? StackTrace.current),
  );
}

/// Produces a [MutationIgnored] for [reason] the way a real mutation does.
Future<MutationResult<T>> ignoredResult<T>(MutationIgnoreReason reason) {
  switch (reason) {
    case MutationIgnoreReason.busy:
      final Mutation<T> mutation = Mutation<T>(
        concurrency: MutationConcurrency.ignoreIfBusy,
      );
      unawaited(mutation.run(() => Completer<T>().future));
      return mutation.run(() => Completer<T>().future);

    case MutationIgnoreReason.replaced:
      final Mutation<T> mutation = Mutation<T>(
        concurrency: MutationConcurrency.latestOnly,
      );
      final Completer<T> replaced = Completer<T>();
      final Future<MutationResult<T>> result = mutation.run(
        () => replaced.future,
      );
      unawaited(mutation.run(() => Completer<T>().future));
      // A replaced execution completes once its operation does.
      replaced.completeError(StateError('Replaced.'));
      return result;

    case MutationIgnoreReason.reset:
      final Mutation<T> mutation = Mutation<T>(
        concurrency: MutationConcurrency.queue,
      );
      unawaited(mutation.run(() => Completer<T>().future));
      final Future<MutationResult<T>> queued = mutation.run(
        () => Completer<T>().future,
      );
      mutation.reset();
      return queued;

    case MutationIgnoreReason.disposed:
      final Mutation<T> mutation = Mutation<T>(
        concurrency: MutationConcurrency.queue,
      );
      unawaited(mutation.run(() => Completer<T>().future));
      final Future<MutationResult<T>> queued = mutation.run(
        () => Completer<T>().future,
      );
      mutation.dispose();
      return queued;
  }
}
