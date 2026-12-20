part of 'mutation.dart';

/// How a [Mutation] handles a [Mutation.run] call while another execution is
/// active.
///
/// For two overlapping executions, A then B:
///
/// ```text
/// run(A) ──────────┐
///     run(B) ──────────┐
///
/// parallel      A and B publish; the state is the last to complete.
/// latestOnly    B replaces A: only B publishes.
/// ignoreIfBusy  B is ignored and never starts: only A publishes.
/// queue         B starts once A completes: both publish, in order.
/// ```
///
/// The default is [parallel]. Change it for every mutation through
/// [configureMutations], or for one mutation through its constructor:
///
/// ```dart
/// final Mutation<void> submitOrder = Mutation<void>(
///   concurrency: MutationConcurrency.ignoreIfBusy,
/// );
/// ```
///
/// Ignored executions complete with [MutationIgnored], and never change the
/// state or call their callbacks. Their operations aren't cancelled: a
/// replaced request still runs to the end, but its outcome is ignored.
enum MutationConcurrency {
  /// Starts every execution immediately.
  ///
  /// Every execution publishes its outcome and calls its callbacks. The state
  /// reflects the execution that completed last.
  ///
  /// Suits independent operations whose outcomes all matter, such as adding
  /// several items to a cart.
  parallel,

  /// Starts every execution immediately, and replaces older executions whose
  /// outcomes haven't been committed.
  ///
  /// Replaced executions keep running, but their outcomes are ignored: they
  /// complete with [MutationIgnored] and [MutationIgnoreReason.replaced].
  ///
  /// Suits operations where only the newest input matters, such as saving a
  /// draft while the user types.
  latestOnly,

  /// Ignores new executions while another execution is active.
  ///
  /// An ignored execution never starts, and completes with [MutationIgnored]
  /// and [MutationIgnoreReason.busy].
  ///
  /// Suits operations that must not run twice at once, such as submitting a
  /// payment or a form.
  ignoreIfBusy,

  /// Runs executions one at a time, in the order they were requested.
  ///
  /// Every execution publishes its outcome, unless it's invalidated by
  /// [Mutation.reset] or [Mutation.dispose] first. Each queued execution
  /// publishes [MutationLoading] when it starts.
  ///
  /// Suits operations that must all run, in order, such as sending chat
  /// messages.
  queue,
}
