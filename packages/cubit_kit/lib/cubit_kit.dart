/// Async state, mutations, and widgets for Cubit and Bloc.
///
/// - `SourceCubit` and `SourceBloc` are a `Cubit` and a `Bloc` that the state
///   widgets can listen to. They create mutations, tasks, and other
///   resources, and dispose them when they close.
/// - `FutureCubit` and `StreamCubit` load their own `AsyncState`, and share
///   `AsyncCubit` as a base for mixins.
/// - `BlocSourceMixin` makes any other Cubit or Bloc work with the state
///   widgets.
/// - `context.source<B>()` looks a provided Cubit or Bloc up for them.
/// - `CubitKit.configure` sets the error mapping, and the observer and
///   default concurrency of mutations.
///
/// It re-exports async_state, mutations, rate_kit, and state_widgets. Import
/// flutter_bloc itself for `BlocProvider` and its other widgets.
library;

export 'package:async_state/async_state.dart'
    hide configureAsyncState, resetAsyncStateForTesting;
export 'package:mutations/mutations.dart'
    hide configureMutations, resetMutationsForTesting;
export 'package:rate_kit/rate_kit.dart';
export 'package:state_core/state_core.dart'
    show
        DisposableDisposeWith,
        ResourceScope,
        StreamSubscriptionDisposeWith,
        TimerDisposeWith;
export 'package:state_widgets/state_widgets.dart';

export 'src/async_state/index.dart';
export 'src/core/index.dart';
export 'src/source/index.dart';
