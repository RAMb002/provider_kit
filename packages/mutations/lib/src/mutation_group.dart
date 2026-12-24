part of 'mutation.dart';

/// Manages independent [Mutation]s identified by a key.
///
/// A [Mutation] holds the state of one operation. Some operations, however,
/// run independently for many items. Imagine a list of todos where every
/// item has its own delete button: each todo needs its own state, so that
/// deleting one todo doesn't show every delete button as loading.
///
/// [MutationGroup] provides a separate [Mutation] for each key:
///
/// ```dart
/// final MutationGroup<void> deleteTodo = MutationGroup<void>();
///
/// final Mutation<void> mutation = deleteTodo(todo.id);
///
/// await mutation.run(() => api.deleteTodo(todo.id));
/// ```
///
/// The group keeps one mutation per key:
///
/// ```text
/// deleteTodo
/// ├── 1 → Mutation<void>
/// ├── 2 → Mutation<void>
/// ├── 3 → Mutation<void>
/// └── ...
/// ```
///
/// Each mutation has its own independent state:
///
/// ```text
/// Todo 1 → Loading
/// Todo 2 → Idle
/// Todo 3 → Error
/// ```
///
/// ### Why not create a mutation for every item?
///
/// A mutation created by each item's own object lives only as long as that
/// object. Items of a list are often recreated, for example as a list scrolls
/// or reloads, and each new object would start from a fresh, idle mutation.
///
/// A group ties the mutation to the item's key instead. Requesting the same
/// key returns the existing mutation while the group keeps it, so a
/// recreated item finds its state again:
///
/// ```dart
/// final MutationGroup<void> deleteTodo = MutationGroup<void>();
///
/// final Mutation<void> first = deleteTodo('todo_1');
/// final Mutation<void> second = deleteTodo('todo_1');
///
/// print(identical(first, second)); // true
/// ```
///
/// ### Execution results
///
/// Each mutation of a group runs, publishes states, calls callbacks, and
/// returns [MutationResult]s like any other [Mutation]. See [Mutation.run]
/// for details.
///
/// ### Concurrency
///
/// The group uses the default policy set through [configureMutations], or
/// [MutationConcurrency.parallel] when not configured. Choose another policy
/// for every mutation of the group:
///
/// ```dart
/// final MutationGroup<void> deleteTodo = MutationGroup<void>(
///   concurrency: MutationConcurrency.ignoreIfBusy,
/// );
/// ```
///
/// The policy applies to each key on its own: executions for one key never
/// affect executions for another key. See [MutationConcurrency] for the
/// available policies.
///
/// Cancelling works per key as well: inside the action of a key's mutation,
/// [Mutation.whenOutdated] completes only when that execution is replaced,
/// reset, or disposed, including when the group disposes the key:
///
/// ```dart
/// final Mutation<void> mutation = deleteTodo(todo.id);
///
/// await mutation.run(
///   () => api.deleteTodo(todo.id, cancelled: mutation.whenOutdated),
/// );
/// ```
///
/// ### Automatic disposal
///
/// The group disposes a mutation and forgets its key once the mutation is
/// unused, depending on its state:
///
/// - [MutationIdle] is disposed when unused.
/// - [MutationLoading] is kept until its executions complete.
/// - [MutationSuccess] is disposed when unused, unless kept alive.
/// - [MutationError] is disposed when unused, unless kept alive.
///
/// A mutation is unused when it has no subscriptions and no pending
/// executions. A mutation that was never subscribed to or run is kept until
/// it's used. The check runs in a microtask, so a mutation can be subscribed
/// to right after it's requested or its last subscription is cancelled.
///
/// This keeps the group from holding every mutation it ever created, which
/// matters for large or continuously growing lists. A loading mutation is
/// kept even without subscriptions, so its operation can finish without
/// losing its state while nothing listens to it.
///
/// ### Keeping completed states alive
///
/// Successes and errors are disposed when unused by default. Keep either
/// state by adding it to [keepAliveStates]:
///
/// ```dart
/// final MutationGroup<void> deleteTodo = MutationGroup<void>(
///   keepAliveStates: <KeepAliveState>{KeepAliveState.success},
/// );
/// ```
///
/// Here, successful mutations stay in the group after their last
/// subscription is cancelled, while idle and failed mutations are still
/// disposed. To keep both successes and errors:
///
/// ```dart
/// final MutationGroup<void> deleteTodo = MutationGroup<void>(
///   keepAliveStates: <KeepAliveState>{
///     KeepAliveState.success,
///     KeepAliveState.error,
///   },
/// );
/// ```
///
/// Keeping a state is useful when its result must stay available after
/// whatever showed it stops listening for a while.
///
/// Be careful with kept states in large or long-lived groups: kept mutations
/// stay in memory until they are reset, disposed, or the group is disposed.
///
/// ### Manual disposal
///
/// Dispose the mutation of one key, for example when its item is deleted:
///
/// ```dart
/// deleteTodo.dispose(todo.id);
/// ```
///
/// Dispose every mutation of the group when it is no longer needed:
///
/// ```dart
/// deleteTodo.dispose();
/// ```
///
/// Disposed mutations are forgotten. The group stays usable: a key requested
/// again gets a new mutation.
///
/// ### When should I use MutationGroup?
///
/// Use a [Mutation] when one operation has one shared state:
///
/// ```dart
/// final Mutation<void> signOut = Mutation<void>();
/// ```
///
/// Use a [MutationGroup] when the same operation needs independent state for
/// several keys:
///
/// ```dart
/// final MutationGroup<void> deleteTodo = MutationGroup<void>();
///
/// deleteTodo(firstTodo.id); // independent state
/// deleteTodo(secondTodo.id); // independent state
/// ```
///
/// A key is usually an entity ID, a list item ID, or any other value that
/// uniquely identifies what the operation applies to. Keys are compared with
/// `==`.
final class MutationGroup<T> implements Disposable {
  /// Creates an empty group.
  ///
  /// [concurrency] is the policy of every mutation of the group. It defaults
  /// to the policy set through [configureMutations], or
  /// [MutationConcurrency.parallel] when not configured.
  ///
  /// [keepAliveStates] lists the states whose unused mutations are kept
  /// instead of disposed. By default, unused idle, successful, and failed
  /// mutations are disposed, and loading mutations are kept until their
  /// executions complete. The set is copied, so later changes to it don't
  /// affect the group.
  ///
  /// ```dart
  /// final MutationGroup<void> deleteTodo = MutationGroup<void>(
  ///   concurrency: MutationConcurrency.ignoreIfBusy,
  ///   keepAliveStates: <KeepAliveState>{KeepAliveState.error},
  /// );
  /// ```
  MutationGroup({
    MutationConcurrency? concurrency,
    Set<KeepAliveState> keepAliveStates = const <KeepAliveState>{},
  }) : concurrency = concurrency ?? defaultMutationConcurrency,
       keepAliveStates = Set<KeepAliveState>.unmodifiable(keepAliveStates);

  /// The policy of every mutation of this group.
  final MutationConcurrency concurrency;

  /// The states whose unused mutations are kept instead of disposed.
  final Set<KeepAliveState> keepAliveStates;

  final Map<Object, Mutation<T>> _mutations = <Object, Mutation<T>>{};

  /// Returns the mutation of [key], and creates it on first use.
  ///
  /// The same key returns the same mutation while the group keeps it. Once
  /// that mutation is disposed, the key gets a new mutation.
  Mutation<T> call(Object key) {
    final Mutation<T>? existing = _mutations[key];
    if (existing != null) return existing;

    final Mutation<T> mutation = Mutation<T>(concurrency: concurrency);
    mutation._groupEntry = _MutationGroupEntry<T>(this, key, mutation);
    _mutations[key] = mutation;

    return mutation;
  }

  /// Disposes the mutation of [key], or every mutation of this group when
  /// [key] is `null`.
  ///
  /// Disposed mutations are forgotten, so a key requested again gets a new
  /// mutation. Disposing a key without a mutation has no effect.
  @override
  void dispose([Object? key]) {
    if (key != null) {
      _mutations[key]?.dispose();
      return;
    }

    for (final Mutation<T> mutation in _mutations.values.toList()) {
      mutation.dispose();
    }
  }

  /// Whether [mutation] is unused and its state isn't kept.
  bool _canDispose(Mutation<T> mutation) {
    final bool isStateKept = switch (mutation.state) {
      MutationIdle<T>() => false,
      MutationLoading<T>() => true,
      MutationSuccess<T>() => keepAliveStates.contains(KeepAliveState.success),
      MutationError<T>() => keepAliveStates.contains(KeepAliveState.error),
    };

    return !isStateKept && !mutation._isInUse;
  }

  void _forget(Object key) => _mutations.remove(key);
}

/// A state whose unused mutations a [MutationGroup] keeps instead of
/// disposing them.
///
/// Idle mutations are always disposed when unused, and loading mutations are
/// always kept until their executions complete, so only the completed states
/// can be kept:
///
/// ```dart
/// final MutationGroup<void> deleteTodo = MutationGroup<void>(
///   keepAliveStates: <KeepAliveState>{KeepAliveState.error},
/// );
/// ```
enum KeepAliveState {
  /// Keeps mutations whose state is [MutationSuccess].
  success,

  /// Keeps mutations whose state is [MutationError].
  error,
}

/// Links a [Mutation] to the [MutationGroup] that created it.
final class _MutationGroupEntry<T> {
  _MutationGroupEntry(this._group, this._key, this._mutation);

  final MutationGroup<T> _group;
  final Object _key;
  final Mutation<T> _mutation;

  bool _isDisposalCheckScheduled = false;

  /// Called after a subscription is cancelled, the state changes, or an
  /// execution completes: the mutation may have become unused.
  ///
  /// Checks in a microtask, once any notification in progress has ended and
  /// the cancelled subscriptions are removed, and disposes the mutation if
  /// it's unused.
  void onUsageChanged() {
    if (_isDisposalCheckScheduled) return;

    _isDisposalCheckScheduled = true;
    scheduleMicrotask(() {
      _isDisposalCheckScheduled = false;

      if (!_mutation.isDisposed && _group._canDispose(_mutation)) {
        _mutation.dispose();
      }
    });
  }

  /// Called when the mutation is disposed, by the group or directly.
  void onDisposed() => _group._forget(_key);
}
