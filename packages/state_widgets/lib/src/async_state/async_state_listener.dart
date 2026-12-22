import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:nested/nested.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';
import 'package:state_widgets/src/async_state/internal/async_state_listeners.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';
import 'package:state_widgets/src/async_state/internal/combined_async_state_engine.dart';
import 'package:state_widgets/src/engine/state_engine.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// {@template state_widgets.async_state_listener}
/// Calls a listener for each case of the [AsyncState] of a [StateSource],
/// when it changes.
///
/// Use it for side effects, such as showing a message or navigating. The
/// widget shows its [child], which isn't rebuilt.
///
/// ```dart
/// AsyncStateListener(
///   source: (context) => checkoutNotifier,
///   onError: (context, details) =>
///       showErrorSnackBar(context, details.message),
///   onData: (context, order) => Navigator.of(context).pushNamed('/thanks'),
///   child: const CheckoutPage(),
/// );
/// ```
///
/// Empty data, an empty [Iterable] or [Map] or what `emptyWhen` decides,
/// goes to [onEmpty] when it's given, or else to [onData].
/// {@endtemplate}
///
/// {@macro state_widgets.async_state.messages}
///
/// {@template state_widgets.async_state_listener.combine}
/// ### Listening to several sources
///
/// Use [AsyncStateListener.combine] when a side effect depends on several
/// sources of [AsyncState]. The `source` callback reads each one through
/// `.watch` and returns them in any shape. [onData] receives that value once
/// every source has data:
///
/// ```dart
/// AsyncStateListener.combine(
///   source: (context) => (
///     order: orderNotifier.watch,
///     payment: paymentNotifier.watch,
///   ),
///   onData: (context, state) => showReceipt(context, state.order.data),
///   child: const CheckoutPage(),
/// );
/// ```
/// {@endtemplate}
abstract class AsyncStateListener<T> extends SingleChildStatelessWidget {
  const AsyncStateListener._({
    super.key,
    this.onInitial,
    this.onLoading,
    this.onData,
    this.onError,
    this.onEmpty,
    this.callListenerOnInit = false,
    super.child,
  });

  /// {@macro state_widgets.async_state_listener}
  ///
  /// {@macro state_widgets.async_state.messages}
  ///
  /// ### `emptyWhen`
  ///
  /// {@macro state_widgets.async_state.empty_when}
  ///
  /// {@macro state_widgets.async_state_listener.combine}
  const factory AsyncStateListener({
    Key? key,
    required StateSourceResolver<AsyncState<T>> source,
    InitialStateListener? onInitial,
    LoadingStateListener? onLoading,
    DataStateListener<T>? onData,
    ErrorStateListener? onError,
    EmptyStateListener? onEmpty,
    ListenWhen<AsyncState<T>>? listenWhen,
    EmptyWhen<T>? emptyWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _AsyncStateListener<T>;

  /// {@macro state_widgets.async_state_listener.combine}
  ///
  /// {@macro state_widgets.async_state.combined_source}
  ///
  /// {@macro state_widgets.async_state.combined_aggregation}
  const factory AsyncStateListener.combine({
    Key? key,
    required CombinedStateSource<T> source,
    InitialStateListener? onInitial,
    LoadingStateListener? onLoading,
    DataStateListener<T>? onData,
    ErrorStateListener? onError,
    EmptyStateListener? onEmpty,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _CombinedAsyncStateListener<T>;

  /// {@template state_widgets.async_state.on_initial}
  /// Called when the state becomes [AsyncInitial].
  /// {@endtemplate}
  final InitialStateListener? onInitial;

  /// {@template state_widgets.async_state.on_loading}
  /// Called when the state becomes [AsyncLoading].
  ///
  /// Receives the resolved message and the progress.
  /// {@endtemplate}
  final LoadingStateListener? onLoading;

  /// {@template state_widgets.async_state.on_data}
  /// Called when the state becomes [AsyncData], or its data changes.
  ///
  /// Receives the data, which is empty only without an `onEmpty`.
  /// {@endtemplate}
  final DataStateListener<T>? onData;

  /// {@template state_widgets.async_state.on_error}
  /// Called when the state becomes [AsyncError].
  ///
  /// Receives the resolved error information, the original error and stack
  /// trace, and the retry callback.
  /// {@endtemplate}
  final ErrorStateListener? onError;

  /// {@template state_widgets.async_state.on_empty}
  /// Called when the state becomes empty data: an empty [Iterable] or [Map],
  /// or what `emptyWhen` decides.
  ///
  /// Receives a callback that rebuilds the source when it implements
  /// [AsyncOperations], showing the loading state. Without it, `onData`
  /// receives empty data.
  /// {@endtemplate}
  final EmptyStateListener? onEmpty;

  /// {@macro state_widgets.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  AsyncStateListeners<T> get _listeners {
    return AsyncStateListeners(
      onInitial: onInitial,
      onLoading: onLoading,
      onData: onData,
      onError: onError,
      onEmpty: onEmpty,
      handleEmpty: true,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<InitialStateListener?>.has('onInitial', onInitial),
      )
      ..add(
        ObjectFlagProperty<LoadingStateListener?>.has('onLoading', onLoading),
      )
      ..add(ObjectFlagProperty<DataStateListener<T>?>.has('onData', onData))
      ..add(ObjectFlagProperty<ErrorStateListener?>.has('onError', onError))
      ..add(ObjectFlagProperty<EmptyStateListener?>.has('onEmpty', onEmpty))
      ..add(
        DiagnosticsProperty<bool>(
          'callListenerOnInit',
          callListenerOnInit,
          defaultValue: false,
        ),
      );
  }
}

final class _AsyncStateListener<T> extends AsyncStateListener<T> {
  const _AsyncStateListener({
    super.key,
    required this.source,
    super.onInitial,
    super.onLoading,
    super.onData,
    super.onError,
    super.onEmpty,
    this.listenWhen,
    this.emptyWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final StateSourceResolver<AsyncState<T>> source;

  final ListenWhen<AsyncState<T>>? listenWhen;

  final EmptyWhen<T>? emptyWhen;

  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    final AsyncStateListeners<T> listeners = _listeners;
    final StateSource<AsyncState<T>> resolved = source(context);

    return StateEngine<AsyncState<T>>(
      source: resolved,
      listener: (context, state) => listeners.notify(
        context,
        AsyncStatePresentation.single(
          state,
          onReload: reloadCallback(resolved),
          emptyWhen: emptyWhen,
        ),
      ),
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'AsyncStateListener<$T>',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<StateSourceResolver<AsyncState<T>>>.has(
          'source',
          source,
        ),
      )
      ..add(
        ObjectFlagProperty<ListenWhen<AsyncState<T>>?>.has(
          'listenWhen',
          listenWhen,
        ),
      )
      ..add(ObjectFlagProperty<EmptyWhen<T>?>.has('emptyWhen', emptyWhen));
  }
}

final class _CombinedAsyncStateListener<T> extends AsyncStateListener<T> {
  const _CombinedAsyncStateListener({
    super.key,
    required this.source,
    super.onInitial,
    super.onLoading,
    super.onData,
    super.onError,
    super.onEmpty,
    this.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final CombinedStateSource<T> source;

  final ListenWhen<T>? listenWhen;

  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return CombinedAsyncStateEngine<T>(
      source: source,
      listener: _listeners.notify,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'AsyncStateListener<$T>.combine',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<CombinedStateSource<T>>.has('source', source))
      ..add(ObjectFlagProperty<ListenWhen<T>?>.has('listenWhen', listenWhen));
  }
}
