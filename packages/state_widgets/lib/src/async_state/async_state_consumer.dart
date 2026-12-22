import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';
import 'package:state_widgets/src/async_state/internal/async_state_listeners.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presenter.dart';
import 'package:state_widgets/src/async_state/internal/combined_async_state_engine.dart';
import 'package:state_widgets/src/engine/state_engine.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// {@template state_widgets.async_state_consumer}
/// An [AsyncStateBuilder] and an [AsyncStateListener] in one widget.
///
/// It builds a widget for each case of the [AsyncState] of a [StateSource],
/// and calls a listener when it changes:
///
/// ```dart
/// AsyncStateConsumer(
///   source: (context) => profileNotifier,
///   onError: (context, details) =>
///       showErrorSnackBar(context, details.message),
///   dataBuilder: (context, profile, child) => ProfileView(profile),
/// );
/// ```
///
/// Only [dataBuilder] is required. The other states use the builders given
/// here, or else the app's `AsyncStateWidgetDefaults`.
/// {@endtemplate}
///
/// {@macro state_widgets.async_state.messages}
///
/// {@template state_widgets.async_state_consumer.combine}
/// ### Using several sources
///
/// Use [AsyncStateConsumer.combine] when the UI depends on several sources of
/// [AsyncState]. The `source` callback reads each one through `.watch` and
/// returns them in any shape. [dataBuilder] and [onData] receive that value
/// once every source has data:
///
/// ```dart
/// AsyncStateConsumer.combine(
///   source: (context) => (
///     movies: moviesNotifier.watch,
///     profile: profileNotifier.watch,
///   ),
///   onError: (context, details) =>
///       showErrorSnackBar(context, details.message),
///   dataBuilder: (context, state, child) => Dashboard(
///     movies: state.movies.data,
///     profile: state.profile.data,
///   ),
/// );
/// ```
/// {@endtemplate}
abstract class AsyncStateConsumer<T> extends StatelessWidget {
  const AsyncStateConsumer._({
    super.key,
    required this.dataBuilder,
    this.initialBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.emptyBuilder,
    this.onInitial,
    this.onLoading,
    this.onData,
    this.onError,
    this.onEmpty,
    this.handleEmpty = true,
    this.isSliver = false,
    this.callListenerOnInit = false,
    this.child,
  }) : assert(
         handleEmpty || (emptyBuilder == null && onEmpty == null),
         'emptyBuilder and onEmpty are never used when handleEmpty is false.',
       );

  /// {@macro state_widgets.async_state_consumer}
  ///
  /// {@macro state_widgets.async_state.messages}
  ///
  /// ### `emptyWhen`
  ///
  /// {@macro state_widgets.async_state.empty_when}
  ///
  /// {@macro state_widgets.async_state_consumer.combine}
  const factory AsyncStateConsumer({
    Key? key,
    required StateSourceResolver<AsyncState<T>> source,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    LoadingStateBuilder? loadingBuilder,
    ErrorStateBuilder? errorBuilder,
    EmptyStateBuilder? emptyBuilder,
    InitialStateListener? onInitial,
    LoadingStateListener? onLoading,
    DataStateListener<T>? onData,
    ErrorStateListener? onError,
    EmptyStateListener? onEmpty,
    BuildWhen<AsyncState<T>>? buildWhen,
    ListenWhen<AsyncState<T>>? listenWhen,
    EmptyWhen<T>? emptyWhen,
    bool handleEmpty,
    bool isSliver,
    bool callListenerOnInit,
    Widget? child,
  }) = _AsyncStateConsumer<T>;

  /// {@macro state_widgets.async_state_consumer.combine}
  ///
  /// {@macro state_widgets.async_state.combined_source}
  ///
  /// {@macro state_widgets.async_state.combined_aggregation}
  const factory AsyncStateConsumer.combine({
    Key? key,
    required CombinedStateSource<T> source,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    LoadingStateBuilder? loadingBuilder,
    ErrorStateBuilder? errorBuilder,
    EmptyStateBuilder? emptyBuilder,
    InitialStateListener? onInitial,
    LoadingStateListener? onLoading,
    DataStateListener<T>? onData,
    ErrorStateListener? onError,
    EmptyStateListener? onEmpty,
    BuildWhen<T>? buildWhen,
    ListenWhen<T>? listenWhen,
    bool handleEmpty,
    bool isSliver,
    bool callListenerOnInit,
    Widget? child,
  }) = _CombinedAsyncStateConsumer<T>;

  /// {@macro state_widgets.async_state.data_builder}
  final DataStateBuilder<T> dataBuilder;

  /// {@macro state_widgets.async_state.initial_builder}
  final InitialStateBuilder? initialBuilder;

  /// {@macro state_widgets.async_state.loading_builder}
  final LoadingStateBuilder? loadingBuilder;

  /// {@macro state_widgets.async_state.error_builder}
  final ErrorStateBuilder? errorBuilder;

  /// {@macro state_widgets.async_state.empty_builder}
  final EmptyStateBuilder? emptyBuilder;

  /// {@macro state_widgets.async_state.on_initial}
  final InitialStateListener? onInitial;

  /// {@macro state_widgets.async_state.on_loading}
  final LoadingStateListener? onLoading;

  /// {@macro state_widgets.async_state.on_data}
  final DataStateListener<T>? onData;

  /// {@macro state_widgets.async_state.on_error}
  final ErrorStateListener? onError;

  /// {@macro state_widgets.async_state.on_empty}
  final EmptyStateListener? onEmpty;

  /// {@macro state_widgets.async_state.handle_empty}
  ///
  /// When `false`, empty data also goes to `onData`.
  final bool handleEmpty;

  /// {@macro state_widgets.async_state.is_sliver}
  final bool isSliver;

  /// {@macro state_widgets.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  /// {@macro state_widgets.async_state.child}
  final Widget? child;

  AsyncStatePresenter<T> get _presenter {
    return AsyncStatePresenter(
      dataBuilder: dataBuilder,
      initialBuilder: initialBuilder,
      loadingBuilder: loadingBuilder,
      errorBuilder: errorBuilder,
      emptyBuilder: emptyBuilder,
      handleEmpty: handleEmpty,
      isSliver: isSliver,
    );
  }

  AsyncStateListeners<T> get _listeners {
    return AsyncStateListeners(
      onInitial: onInitial,
      onLoading: onLoading,
      onData: onData,
      onError: onError,
      onEmpty: onEmpty,
      handleEmpty: handleEmpty,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<DataStateBuilder<T>>.has('dataBuilder', dataBuilder),
      )
      ..add(
        ObjectFlagProperty<InitialStateBuilder?>.has(
          'initialBuilder',
          initialBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<LoadingStateBuilder?>.has(
          'loadingBuilder',
          loadingBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<ErrorStateBuilder?>.has(
          'errorBuilder',
          errorBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<EmptyStateBuilder?>.has(
          'emptyBuilder',
          emptyBuilder,
        ),
      )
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
          'handleEmpty',
          handleEmpty,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('isSliver', isSliver, defaultValue: false),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'callListenerOnInit',
          callListenerOnInit,
          defaultValue: false,
        ),
      )
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }
}

final class _AsyncStateConsumer<T> extends AsyncStateConsumer<T> {
  const _AsyncStateConsumer({
    super.key,
    required this.source,
    required super.dataBuilder,
    super.initialBuilder,
    super.loadingBuilder,
    super.errorBuilder,
    super.emptyBuilder,
    super.onInitial,
    super.onLoading,
    super.onData,
    super.onError,
    super.onEmpty,
    this.buildWhen,
    this.listenWhen,
    this.emptyWhen,
    super.handleEmpty,
    super.isSliver,
    super.callListenerOnInit,
    super.child,
  }) : assert(
         handleEmpty || emptyWhen == null,
         'emptyWhen is never used when handleEmpty is false.',
       ),
       super._();

  final StateSourceResolver<AsyncState<T>> source;

  final BuildWhen<AsyncState<T>>? buildWhen;

  final ListenWhen<AsyncState<T>>? listenWhen;

  final EmptyWhen<T>? emptyWhen;

  @override
  Widget build(BuildContext context) {
    final AsyncStatePresenter<T> presenter = _presenter;
    final AsyncStateListeners<T> listeners = _listeners;
    final StateSource<AsyncState<T>> resolved = source(context);
    final VoidCallback? onReload = reloadCallback(resolved);

    return StateEngine<AsyncState<T>>(
      source: resolved,
      listener: (context, state) => listeners.notify(
        context,
        AsyncStatePresentation.single(
          state,
          onReload: onReload,
          emptyWhen: emptyWhen,
        ),
      ),
      listenWhen: listenWhen,
      buildWhen: buildWhen,
      callListenerOnInit: callListenerOnInit,
      builder: (context, state, child) => presenter.build(
        context,
        AsyncStatePresentation.single(
          state,
          onReload: onReload,
          emptyWhen: emptyWhen,
        ),
        child,
      ),
      widgetName: 'AsyncStateConsumer<$T>',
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
        ObjectFlagProperty<BuildWhen<AsyncState<T>>?>.has(
          'buildWhen',
          buildWhen,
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

final class _CombinedAsyncStateConsumer<T> extends AsyncStateConsumer<T> {
  const _CombinedAsyncStateConsumer({
    super.key,
    required this.source,
    required super.dataBuilder,
    super.initialBuilder,
    super.loadingBuilder,
    super.errorBuilder,
    super.emptyBuilder,
    super.onInitial,
    super.onLoading,
    super.onData,
    super.onError,
    super.onEmpty,
    this.buildWhen,
    this.listenWhen,
    super.handleEmpty,
    super.isSliver,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final CombinedStateSource<T> source;

  final BuildWhen<T>? buildWhen;

  final ListenWhen<T>? listenWhen;

  @override
  Widget build(BuildContext context) {
    return CombinedAsyncStateEngine<T>(
      source: source,
      listener: _listeners.notify,
      listenWhen: listenWhen,
      buildWhen: buildWhen,
      callListenerOnInit: callListenerOnInit,
      builder: _presenter.build,
      widgetName: 'AsyncStateConsumer<$T>.combine',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<CombinedStateSource<T>>.has('source', source))
      ..add(ObjectFlagProperty<BuildWhen<T>?>.has('buildWhen', buildWhen))
      ..add(ObjectFlagProperty<ListenWhen<T>?>.has('listenWhen', listenWhen));
  }
}
