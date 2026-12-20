## 0.1.0

- Add `Mutation`, which runs an operation, publishes its `MutationState`, and
  returns a `MutationResult` for each execution. It is a `StateSource`:
  listen to it with `subscribe`.
- Add `MutationState` with `MutationIdle`, `MutationLoading`,
  `MutationSuccess`, and `MutationError`.
- Add `MutationResult` with `MutationSucceeded`, `MutationErrored`, and
  `MutationIgnored`, and `MutationIgnoreReason`.
- Add `MutationConcurrency` with the `parallel`, `latestOnly`, `ignoreIfBusy`,
  and `queue` policies.
- Add `Mutation.whenOutdated`, which completes when the running execution is
  replaced, reset, or disposed, to cancel its work.
- Add `MutationGroup`, which keeps an independent mutation per key and
  disposes unused ones, and `KeepAliveState` to keep successes or errors.
- Add `configureMutations` for the observer, the error mapping, and the
  default concurrency of every mutation.
- Report the creation, state changes, failed executions, and disposal of
  every mutation to the configured `StateObserver`.
