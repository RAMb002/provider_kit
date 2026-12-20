/// Framework-independent mutations: observable states for operations that
/// change data, such as saving a form or deleting an item.
///
/// - `Mutation` runs an operation, publishes its `MutationState`, and returns
///   a `MutationResult` for each execution. Its `whenOutdated` cancels work
///   that a newer execution, a reset, or a disposal makes outdated.
/// - `MutationConcurrency` decides how overlapping executions are handled.
/// - `MutationGroup` keeps an independent mutation per key, and disposes the
///   ones no longer in use.
/// - `configureMutations` sets the observer, the error mapping, and the
///   default concurrency of every mutation.
library;

export 'package:state_core/state_core.dart'
    show
        ErrorInfo,
        ErrorInfoMapper,
        StateChange,
        StateObserver,
        StateSource,
        StateSourceListener,
        StateSubscription;

export 'src/mutation.dart';
export 'src/mutation_callbacks.dart';
export 'src/mutations_configuration.dart'
    show configureMutations, resetMutationsForTesting;
