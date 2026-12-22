import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';
import 'package:state_widgets/src/async_state/async_state_widget_defaults.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presenter.dart';

/// {@template state_widgets.async_state_view}
/// Builds a widget for each case of an [AsyncState].
///
/// It shows the [state] it's given and listens to nothing, so it suits a
/// state at hand while building, such as one combined with async_state's
/// `combine`:
///
/// ```dart
/// StateBuilder.combine(
///   source: (context) => (moviesNotifier.watch, profileNotifier.watch),
///   builder: (context, states, child) => AsyncStateView(
///     state: states.combine(),
///     dataBuilder: (context, data, child) =>
///         Dashboard(movies: data.$1, profile: data.$2),
///   ),
/// );
/// ```
///
/// Only [dataBuilder] is required. The other states use the builders given
/// here, or else the app's [AsyncStateWidgetDefaults].
///
/// Give the [operations] that load the state, such as its task, to reload
/// it from the empty widget, and from the error widget when the error has no
/// `onRetry` of its own:
///
/// ```dart
/// AsyncStateView(
///   state: state.products,
///   operations: productsTask,
///   dataBuilder: (context, products, child) => ProductList(products),
/// );
/// ```
/// {@endtemplate}
class AsyncStateView<T> extends StatelessWidget {
  /// {@macro state_widgets.async_state_view}
  const AsyncStateView({
    super.key,
    required this.state,
    required this.dataBuilder,
    this.initialBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.emptyBuilder,
    this.operations,
    this.emptyWhen,
    this.handleEmpty = true,
    this.isSliver = false,
    this.child,
  }) : assert(
         handleEmpty || emptyBuilder == null,
         'emptyBuilder is never used when handleEmpty is false.',
       ),
       assert(
         handleEmpty || emptyWhen == null,
         'emptyWhen is never used when handleEmpty is false.',
       );

  /// The state to show.
  final AsyncState<T> state;

  /// The operations that load [state], such as its task or async notifier.
  ///
  /// The empty widget receives a callback that rebuilds them, showing the
  /// loading state, and so does the error widget when the error has no
  /// `onRetry` of its own. Without them, the callbacks are `null`.
  final AsyncOperations? operations;

  /// {@template state_widgets.async_state.empty_when}
  /// Decides whether the data counts as empty.
  ///
  /// Without it, empty data is an empty [Iterable] or [Map]. Use it when the
  /// data is a type of your own, or to count only some data as empty:
  ///
  /// ```dart
  /// emptyWhen: (catalog) => catalog.products.isEmpty,
  /// ```
  ///
  /// It can't be given when `handleEmpty` is `false`.
  /// {@endtemplate}
  final EmptyWhen<T>? emptyWhen;

  /// {@template state_widgets.async_state.data_builder}
  /// Builds the widget for [AsyncData].
  ///
  /// Receives the data, and the widget's `child`. Empty data comes here too
  /// unless it's shown as empty: see `handleEmpty`.
  /// {@endtemplate}
  final DataStateBuilder<T> dataBuilder;

  /// {@template state_widgets.async_state.initial_builder}
  /// Builds the widget for [AsyncInitial].
  ///
  /// Without it, the widget uses [AsyncStateWidgetDefaults.initialBuilder],
  /// or else shows nothing.
  /// {@endtemplate}
  final InitialStateBuilder? initialBuilder;

  /// {@template state_widgets.async_state.loading_builder}
  /// Builds the widget for [AsyncLoading].
  ///
  /// Receives the resolved message and the progress. Without it, the widget
  /// uses [AsyncStateWidgetDefaults.loadingBuilder], or else a built-in
  /// progress indicator.
  /// {@endtemplate}
  final LoadingStateBuilder? loadingBuilder;

  /// {@template state_widgets.async_state.error_builder}
  /// Builds the widget for [AsyncError].
  ///
  /// Receives the resolved error information, the original error and stack
  /// trace, and the retry callback. Without it, the widget uses
  /// [AsyncStateWidgetDefaults.errorBuilder], or else a built-in error
  /// message.
  /// {@endtemplate}
  final ErrorStateBuilder? errorBuilder;

  /// {@template state_widgets.async_state.empty_builder}
  /// Builds the widget for empty data: an empty [Iterable] or [Map], or what
  /// `emptyWhen` decides.
  ///
  /// Receives a reload callback, which rebuilds the source, or
  /// [AsyncStateView.operations], when it implements [AsyncOperations]. It's
  /// `null` when nothing can be reloaded. Without it, the widget uses
  /// [AsyncStateWidgetDefaults.emptyBuilder], or else a built-in "No data
  /// found" message.
  /// {@endtemplate}
  final EmptyStateBuilder? emptyBuilder;

  /// {@template state_widgets.async_state.handle_empty}
  /// Whether empty data shows the empty widget.
  ///
  /// When `false`, empty data goes to `dataBuilder` instead of the app's or
  /// the built-in empty widget. It can't be `false` with an `emptyBuilder`
  /// or an `emptyWhen`.
  /// Defaults to `true`.
  /// {@endtemplate}
  final bool handleEmpty;

  /// {@template state_widgets.async_state.is_sliver}
  /// Whether the widget sits where a sliver is expected, such as in a
  /// [CustomScrollView].
  ///
  /// It's passed to the builders of [AsyncStateWidgetDefaults], and makes
  /// the built-in widgets slivers. Defaults to `false`.
  /// {@endtemplate}
  final bool isSliver;

  /// {@template state_widgets.async_state.child}
  /// A widget passed to `dataBuilder`, for a subtree that doesn't depend on
  /// the data.
  /// {@endtemplate}
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final AsyncStatePresenter<T> presenter = AsyncStatePresenter(
      dataBuilder: dataBuilder,
      initialBuilder: initialBuilder,
      loadingBuilder: loadingBuilder,
      errorBuilder: errorBuilder,
      emptyBuilder: emptyBuilder,
      handleEmpty: handleEmpty,
      isSliver: isSliver,
    );

    return presenter.build(
      context,
      AsyncStatePresentation.single(
        state,
        onReload: reloadCallback(operations),
        emptyWhen: emptyWhen,
      ),
      child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<AsyncState<T>>('state', state))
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
        DiagnosticsProperty<AsyncOperations?>(
          'operations',
          operations,
          defaultValue: null,
        ),
      )
      ..add(ObjectFlagProperty<EmptyWhen<T>?>.has('emptyWhen', emptyWhen))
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
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }
}
