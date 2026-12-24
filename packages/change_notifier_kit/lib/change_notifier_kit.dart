/// A Flutter toolkit built on `ChangeNotifier`.
///
/// - `StateNotifier` and `StateField` hold a value, and `AsyncStateNotifier`
///   holds an `AsyncState` you set yourself.
/// - `FutureNotifier` and `StreamNotifier` load their own `AsyncState`, and
///   share `AsyncNotifier` as a base for mixins.
/// - Notifiers own the fields, mutations, tasks, debouncers, and throttlers
///   they create, and dispose them. `NotifierResourcesMixin` and
///   `StateResourcesMixin` add this to a `ChangeNotifier` and a `State`.
/// - `ChangeNotifierKit.configure` sets the observer, the error mapping, and
///   the default mutation concurrency.
///
/// It re-exports async_state, mutations, rate_kit, and state_widgets, so the
/// notifiers work with `AsyncState`, `Mutation`, and the state widgets.
library;

export 'package:async_state/async_state.dart'
    hide configureAsyncState, resetAsyncStateForTesting;
export 'package:mutations/mutations.dart'
    hide configureMutations, resetMutationsForTesting;
export 'package:rate_kit/rate_kit.dart';
export 'package:state_widgets/state_widgets.dart';

export 'src/async_state/index.dart';
export 'src/cache/index.dart';
export 'src/core/index.dart';
export 'src/observer/index.dart';
export 'src/resources/index.dart';
export 'src/state/index.dart';
