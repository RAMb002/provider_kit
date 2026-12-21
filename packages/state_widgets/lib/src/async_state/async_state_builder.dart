import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';
import 'package:state_widgets/src/async_state/async_state_widget_defaults.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presenter.dart';
import 'package:state_widgets/src/async_state/internal/multi_async_state_engine.dart';
import 'package:state_widgets/src/engine/state_engine.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// {@template state_widgets.async_state_builder}
/// Builds a widget for each case of the [AsyncState] of a [StateSource], and
/// rebuilds when it changes.
///
/// Only [dataBuilder] is required. The other states use the builders given
/// here, or else the app's [AsyncStateWidgetDefaults]:
///
/// ```dart
/// AsyncStateBuilder(
///   source: productsNotifier,
///   dataBuilder: (context, products, child) => ProductList(products),
/// );
/// ```
///
/// A state with its own builder shows that instead:
///
/// ```dart
/// AsyncStateBuilder(
///   source: productsNotifier,
///   loadingBuilder: (context, details) => const ProductsSkeleton(),
///   errorBuilder: (context, details) =>
///       ErrorMessage(details.message, onRetry: details.onRetry),
///   emptyBuilder: (context, onRefresh) => NoProducts(onRefresh: onRefresh),
///   dataBuilder: (context, products, child) => ProductList(products),
/// );
/// ```
/// {@endtemplate}
///
/// {@template state_widgets.async_state.messages}
/// ### Messages
///
/// Loading and error messages can be text or localization keys. They're
/// resolved through [AsyncStateWidgetDefaults.messageResolver] before the
/// builders and listeners receive them. The state itself isn't changed.
/// {@endtemplate}
///
/// {@macro state_widgets.async_state_builder.multi}
abstract class AsyncStateBuilder<T> extends StatelessWidget {
  const AsyncStateBuilder._({
    super.key,
    required this.dataBuilder,
    this.initialBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.emptyBuilder,
    this.handleEmpty = true,
    this.isSliver = false,
    this.child,
  }) : assert(
         handleEmpty || emptyBuilder == null,
         'emptyBuilder is never used when handleEmpty is false.',
       );

  /// {@macro state_widgets.async_state_builder}
  ///
  /// {@macro state_widgets.async_state.messages}
  ///
  /// ### `emptyWhen`
  ///
  /// {@macro state_widgets.async_state.empty_when}
  ///
  /// {@macro state_widgets.async_state_builder.multi}
  const factory AsyncStateBuilder({
    Key? key,
    required StateSource<AsyncState<T>> source,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    LoadingStateBuilder? loadingBuilder,
    ErrorStateBuilder? errorBuilder,
    EmptyStateBuilder? emptyBuilder,
    BuildWhen<AsyncState<T>>? buildWhen,
    EmptyWhen<T>? emptyWhen,
    bool handleEmpty,
    bool isSliver,
    Widget? child,
  }) = _AsyncStateBuilder<T>;

  /// {@template state_widgets.async_state_builder.multi}
  /// ### Building from several sources
  ///
  /// Use [AsyncStateBuilder.multi] when the UI depends on several sources of
  /// [AsyncState]. The `source` callback reads each one through `.watch` and
  /// returns them in any shape, such as a record, a list or a class of your
  /// own. [dataBuilder] receives that value once every source has data:
  ///
  /// ```dart
  /// AsyncStateBuilder.multi(
  ///   source: () => (
  ///     movies: moviesNotifier.watch,
  ///     profile: profileNotifier.watch,
  ///   ),
  ///   dataBuilder: (context, state, child) => Dashboard(
  ///     movies: state.movies.data,
  ///     profile: state.profile.data,
  ///   ),
  /// );
  /// ```
  /// {@endtemplate}
  ///
  /// {@template state_widgets.async_state.multi_source}
  /// ### The `source` callback
  ///
  /// It reads one or more sources through `.watch`, and returns them
  /// together. Every source it reads is tracked, and it runs again whenever
  /// one of them changes, so the sources it reads can change from one run to
  /// the next.
  ///
  /// At least one of them must be a [StateSource] of [AsyncState]. Only
  /// those decide what the widget shows: initial, loading, error, empty, or
  /// data. Retry and refresh reload only them.
  ///
  /// The others are plain sources, such as a search query or a selected
  /// filter. They never show loading, an error, or the empty widget. When
  /// one changes while the widget shows data, the callback runs again and
  /// the data callbacks receive its new value:
  ///
  /// ```dart
  /// AsyncStateBuilder.multi(
  ///   source: () => (
  ///     products: productsNotifier.watch,
  ///     query: queryField.watch,
  ///   ),
  ///   dataBuilder: (context, state, child) => ProductList(
  ///     filterProducts(state.products.data, state.query),
  ///   ),
  /// );
  /// ```
  ///
  /// A source is a source of [AsyncState] by its type: a source typed as
  /// `StateSource<Object?>` counts as plain even when its value is an
  /// [AsyncState].
  /// {@endtemplate}
  ///
  /// {@template state_widgets.async_state.multi_aggregation}
  /// ### How the states are combined
  ///
  /// The sources are taken in the order they're read through `.watch`, with
  /// the priority of async_state's `combine`:
  ///
  /// 1. **Error**, when any source is in [AsyncError].
  /// 2. **Initial**, when no source is in error and any is in
  ///    [AsyncInitial].
  /// 3. **Loading**, when no source is in error or initial and any is in
  ///    [AsyncLoading].
  /// 4. **Data**, when every source is in [AsyncData].
  ///
  /// The first source in error supplies the error details. Their retry
  /// callback retries every source in error: through the error's own
  /// `onRetry`, or else by refreshing the source when it implements
  /// [AsyncOperations].
  ///
  /// The first loading source supplies the loading message. The progress is
  /// the average of the progress values given.
  ///
  /// The data callbacks receive the value the `source` callback returned,
  /// unchanged. Each of its states is [AsyncData] then, so `.data` is safe
  /// to read.
  ///
  /// When any source of [AsyncState] holds empty data, an empty [Iterable]
  /// or [Map], the empty widget and `onEmpty` take it, as for a single
  /// source. A plain source holding an empty list doesn't count. Their
  /// refresh callback refreshes each empty source that implements
  /// [AsyncOperations].
  ///
  /// ### Change detection
  ///
  /// The widget reacts only when what it presents changes:
  ///
  /// - **Error**: the first error's details, or the sources that can be
  ///   retried.
  /// - **Initial**: entering it. Staying initial changes nothing.
  /// - **Loading**: the first message, or the average progress.
  /// - **Data**: the value the `source` callback returned, including the
  ///   values of plain sources, or whether any source has empty data.
  ///
  /// For example, while two sources are loading, a new message from the
  /// second one changes nothing. `buildWhen` and `listenWhen` then filter
  /// the changes that remain, and receive the values the `source` callback
  /// returned.
  /// {@endtemplate}
  const factory AsyncStateBuilder.multi({
    Key? key,
    required MultiStateSource<T> source,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    LoadingStateBuilder? loadingBuilder,
    ErrorStateBuilder? errorBuilder,
    EmptyStateBuilder? emptyBuilder,
    BuildWhen<T>? buildWhen,
    bool handleEmpty,
    bool isSliver,
    Widget? child,
  }) = _MultiAsyncStateBuilder<T>;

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

  /// {@macro state_widgets.async_state.handle_empty}
  final bool handleEmpty;

  /// {@macro state_widgets.async_state.is_sliver}
  final bool isSliver;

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

final class _AsyncStateBuilder<T> extends AsyncStateBuilder<T> {
  const _AsyncStateBuilder({
    super.key,
    required this.source,
    required super.dataBuilder,
    super.initialBuilder,
    super.loadingBuilder,
    super.errorBuilder,
    super.emptyBuilder,
    this.buildWhen,
    this.emptyWhen,
    super.handleEmpty,
    super.isSliver,
    super.child,
  }) : assert(
         handleEmpty || emptyWhen == null,
         'emptyWhen is never used when handleEmpty is false.',
       ),
       super._();

  final StateSource<AsyncState<T>> source;

  final BuildWhen<AsyncState<T>>? buildWhen;

  final EmptyWhen<T>? emptyWhen;

  @override
  Widget build(BuildContext context) {
    final AsyncStatePresenter<T> presenter = _presenter;

    return StateEngine<AsyncState<T>>(
      source: source,
      buildWhen: buildWhen,
      builder: (context, state, child) => presenter.build(
        context,
        AsyncStatePresentation.single(
          state,
          onRefresh: refreshCallback(source),
          emptyWhen: emptyWhen,
        ),
        child,
      ),
      widgetName: 'AsyncStateBuilder<$T>',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<StateSource<AsyncState<T>>>('source', source))
      ..add(
        ObjectFlagProperty<BuildWhen<AsyncState<T>>?>.has(
          'buildWhen',
          buildWhen,
        ),
      )
      ..add(ObjectFlagProperty<EmptyWhen<T>?>.has('emptyWhen', emptyWhen));
  }
}

final class _MultiAsyncStateBuilder<T> extends AsyncStateBuilder<T> {
  const _MultiAsyncStateBuilder({
    super.key,
    required this.source,
    required super.dataBuilder,
    super.initialBuilder,
    super.loadingBuilder,
    super.errorBuilder,
    super.emptyBuilder,
    this.buildWhen,
    super.handleEmpty,
    super.isSliver,
    super.child,
  }) : super._();

  final MultiStateSource<T> source;

  final BuildWhen<T>? buildWhen;

  @override
  Widget build(BuildContext context) {
    return MultiAsyncStateEngine<T>(
      source: source,
      buildWhen: buildWhen,
      builder: _presenter.build,
      widgetName: 'AsyncStateBuilder<$T>.multi',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<MultiStateSource<T>>.has('source', source))
      ..add(ObjectFlagProperty<BuildWhen<T>?>.has('buildWhen', buildWhen));
  }
}
