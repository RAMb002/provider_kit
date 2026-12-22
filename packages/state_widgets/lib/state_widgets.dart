/// Flutter widgets for any `StateSource`, and for `AsyncState`.
///
/// - `StateBuilder`, `StateListener`, and `StateConsumer` build from, listen
///   to, and consume one source, or several with `.combine`.
/// - `WatchBuilder` rebuilds from every source its builder reads through
///   `.watch`.
/// - `NestedStateListener` nests several listeners around one child.
/// - `AsyncStateBuilder`, `AsyncStateListener`, and `AsyncStateConsumer` do
///   the same for sources of `AsyncState`, with a builder or a listener for
///   each of its cases. `AsyncStateView` shows an `AsyncState` value.
/// - `AsyncStateWidgetDefaults` sets the app's default widgets for those
///   cases, and resolves their messages, such as localization keys.
library;

export 'package:state_core/state_core.dart'
    show StateSource, StateSourceListener, StateSubscription;

export 'src/async_state/index.dart';
export 'src/state/index.dart';
