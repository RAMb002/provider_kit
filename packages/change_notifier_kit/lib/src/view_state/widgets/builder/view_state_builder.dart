import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart'
    show MultiViewStateEngine, MultiViewStateUtils;
import 'package:change_notifier_kit/src/state/type_defs/state_callbacks.dart';
import 'package:change_notifier_kit/src/state/widgets/state_engine.dart';
import 'package:change_notifier_kit/src/view_state/base/view_state_listenable.dart';
import 'package:change_notifier_kit/src/view_state/multi_view_state/multi_view_state_snapshot.dart';
import 'package:change_notifier_kit/src/view_state/states/view_states.dart';
import 'package:change_notifier_kit/src/view_state/type_defs/view_state_callbacks.dart';
import 'package:change_notifier_kit/src/view_state/utils/view_state_widget_utils.dart';
import 'package:change_notifier_kit/src/view_state/view_state_widget_defaults.dart';
import 'package:change_notifier_kit/src/view_state/widgets/view_state_widget_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'multi_view_state_builder.dart';
part 'view_state_builder_base.dart';
part 'view_state_builder_impl.dart';

/// {@template change_notifier_kit.view_state_builder}
/// A widget that builds its UI based on the specific [ViewState] exposed by a
/// [ViewStateListenable].
///
/// The [ViewStateBuilder] builds different UI components in response to
/// different view states such as `InitialState`, `LoadingState`,
/// `DataState<DataType>`, `EmptyState`, and `ErrorState`. It ensures that the
/// appropriate builder is used based on the current view state.
///
/// If a builder is not supplied for an optional state, the corresponding
/// default widget from [ViewStateWidgetDefaults] is used.
///
/// ### Example Usage:
/// ```dart
/// ViewStateBuilder<MyData>(
///   listenable: myViewStateListenable, // Required
///
///   // Optional: control when the widget rebuilds.
///   rebuildWhen: (previous, current) => true,
///
///   // Optional: defaults to false.
///   isSliver: false,
///
///   // Optional: customize the initial state UI.
///   initialBuilder: (context) =>
///       MyInitialWidget(
///         context: context,
///       ),
///
///   // Optional: customize the loading state UI.
///   loadingBuilder: (context, details) =>
///       MyLoadingWidget(
///         context: context,
///         message: details.message,
///         progress: details.progress,
///       ),
///
///   // Optional: customize the empty state UI.
///   emptyBuilder: (context, details) =>
///       MyEmptyWidget(
///         context: context,
///         message: details.message,
///       ),
///
///   // Optional: customize the error state UI.
///   errorBuilder: (context, details) =>
///       MyErrorWidget(
///         context: context,
///         errorInfo: details.errorInfo,
///         error: details.error,
///         stackTrace: details.stackTrace,
///         onRetry: details.onRetry,
///       ),
///
///   // Optional: reused by dataBuilder.
///   child: const MyStaticWidget(),
///
///   // Required: builds the data state UI.
///   dataBuilder: (context, data, child) =>
///       MyDataWidget(
///         context: context,
///         data: data,
///         child: child,
///       ),
/// );
/// ```
/// {@endtemplate}
///
/// {@template change_notifier_kit.view_state_builder.multi.short}
///
/// ### Building from Multiple View-State Listenables
///
/// Use [ViewStateBuilder.multi] when the UI depends on multiple
/// view-state listenables. Their values are read through `.watch` and
/// automatically tracked.
///
/// ```dart
/// ViewStateBuilder.multi(
///   listenables: () => (
///     user: userNotifier.watch,
///     profile: profileNotifier.watch,
///   ),
///   dataBuilder: (context, state, child) {
///     return Column(
///       children: [
///         Text(state.user.data.toString()),
///         Text(state.profile.data.toString()),
///       ],
///     );
///   },
///   child: const MyPage(),
/// );
/// ```
///
/// The `dataBuilder` receives the combined value returned by the
/// `listenables` callback. Each value is a [ViewState] whose `.data` getter
/// provides the contained data when it is in the data state.
///
/// {@endtemplate}
///
/// See [ViewStateBuilder.multi] for details on building from multiple
/// view-state listenables and handling their combined state.
///
/// {@template change_notifier_kit.view_state_builder.message_localization}
///
/// ### Message localization
///
/// The messages in loading and empty states, and error messages, can be plain
/// text or localization keys. Configure
/// `ViewStateWidgetDefaults.messageResolver` to resolve these messages into
/// localized text.
///
/// Messages are resolved before being passed to the corresponding builder
/// callbacks or default widgets. If no resolver handles a message, the
/// original message is used. Resolving messages does not modify the stored
/// view state or its original error information.
///
/// {@endtemplate}
abstract class ViewStateBuilder<T> extends StatefulWidget {
  @internal
  const ViewStateBuilder.base({
    super.key,
    required this.dataBuilder,
    this.initialBuilder,
    this.errorBuilder,
    this.loadingBuilder,
    this.emptyBuilder,
    this.isSliver = false,
    this.child,
  });

  /// {@template change_notifier_kit.view_state.initial_builder}
  /// Builds the UI when the view state is in [InitialState].
  ///
  /// The callback receives the current [BuildContext].
  /// {@endtemplate}
  final InitialStateBuilder? initialBuilder;

  /// {@template change_notifier_kit.view_state.data_builder}
  /// Builds the UI when the view state is in [DataState].
  ///
  /// The callback receives the current [BuildContext], the data contained in
  /// the [DataState], and the optional [child] widget.
  /// {@endtemplate}
  final DataStateBuilder<T> dataBuilder;

  /// {@template change_notifier_kit.view_state.error_builder}
  /// Builds the UI when the view state is in [ErrorState].
  ///
  /// The callback receives the current [BuildContext] and an
  /// `ErrorStateDetails` object containing the error information, original
  /// error, stack trace, and optional retry callback.
  /// {@endtemplate}
  final ErrorStateBuilder? errorBuilder;

  /// {@template change_notifier_kit.view_state.loading_builder}
  /// Builds the UI when the view state is in [LoadingState].
  ///
  /// The callback receives the current [BuildContext] and a
  /// `LoadingStateDetails` object containing the loading message and
  /// optional progress value.
  /// {@endtemplate}
  final LoadingStateBuilder? loadingBuilder;

  /// {@template change_notifier_kit.view_state.empty_builder}
  /// Builds the UI when the view state is in [EmptyState].
  ///
  /// The callback receives the current [BuildContext] and an
  /// `EmptyStateDetails` object containing the empty-state message.
  /// {@endtemplate}
  final EmptyStateBuilder? emptyBuilder;

  /// {@template change_notifier_kit.view_state.is_sliver}
  /// Whether the default state widgets from [ViewStateWidgetDefaults] should
  /// use sliver-compatible layouts. Applies when a custom builder is not
  /// provided for a state. Defaults to `false`.
  /// {@endtemplate}
  final bool isSliver;

  /// {@template change_notifier_kit.view_state_builder.child}
  /// An optional widget that is passed to [dataBuilder] and is not rebuilt when
  /// the state changes.
  /// {@endtemplate}
  final Widget? child;

  /// {@macro change_notifier_kit.view_state_builder}
  /// {@macro change_notifier_kit.view_state_builder.multi.short}
  /// {@macro change_notifier_kit.view_state_builder.message_localization}
  const factory ViewStateBuilder({
    Key? key,
    required ViewStateListenable<T> listenable,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    ErrorStateBuilder? errorBuilder,
    LoadingStateBuilder? loadingBuilder,
    EmptyStateBuilder? emptyBuilder,
    RebuildWhen<ViewState<T>>? rebuildWhen,
    bool isSliver,
    Widget? child,
  }) = _ViewStateBuilder<T>;

  /// {@template change_notifier_kit.multi_view_state_builder.description}
  /// A widget that builds its UI from the combined [ViewState] of multiple
  /// view-state listenables.
  /// {@endtemplate}
  ///
  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@macro change_notifier_kit.multi_view_state.aggregation}
  ///
  /// {@template change_notifier_kit.multi_view_state_builder.details}
  /// ### Parameters
  ///
  /// - **[listenables]** — Builds the combined state from one or more
  ///   view-state listenables through `.watch`.
  /// - **[initialBuilder]** — Builds the UI for the initial state. Receives the
  ///   context.
  /// - **[loadingBuilder]** — Builds the UI for the loading state. Receives the
  ///   context and `LoadingStateDetails` (message and progress).
  /// - **[emptyBuilder]** — Builds the UI for the empty state. Receives the
  ///   context and `EmptyStateDetails` (message).
  /// - **[errorBuilder]** — Builds the UI for the error state. Receives the
  ///   context and `ErrorStateDetails` (error information, original error,
  ///   stack trace, and optional retry callback). The retry callback retries
  ///   errored listenables that support retrying.
  /// - **[dataBuilder]** — Builds the UI when all watched listenables are in
  ///   [DataState]. Receives the context, the combined value returned by
  ///   [listenables], and the optional [child].
  /// - **[rebuildWhen]** — Controls whether the widget rebuilds when the
  ///   combined state changes.
  /// - **[isSliver]** — Whether the default state widgets from
  ///   [ViewStateWidgetDefaults] should use sliver-compatible layouts.
  ///   Defaults to `false`.
  /// - **[child]** — An optional prebuilt widget passed to [dataBuilder] for
  ///   reuse.
  ///
  /// **Note:** If a builder for a particular state is not provided, the
  /// corresponding default widget from [ViewStateWidgetDefaults] is used.
  ///
  /// ### Usage
  ///
  /// A record can be used when combining view-state listenables of different
  /// types:
  ///
  /// ```dart
  /// ViewStateBuilder.multi(
  ///   listenables: () => (
  ///     user: userNotifier.watch,
  ///     profile: profileNotifier.watch,
  ///     settings: settingsNotifier.watch,
  ///   ),
  ///   dataBuilder: (context, state, child) {
  ///     return Column(
  ///       children: [
  ///         Text(state.user.data.toString()),
  ///         Text(state.profile.data.toString()),
  ///         Text(state.settings.data.toString()),
  ///       ],
  ///     );
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  ///
  /// A list can be used when the combined state should be a list:
  ///
  /// ```dart
  /// ViewStateBuilder.multi(
  ///   listenables: () => [
  ///     firstNotifier.watch,
  ///     secondNotifier.watch,
  ///   ],
  ///   dataBuilder: (context, state, child) {
  ///     return Column(
  ///       children: state
  ///           .map((value) => Text(value.toString()))
  ///           .toList(),
  ///     );
  ///   },
  /// );
  /// ```
  ///
  /// A custom object can be used when you want a dedicated combined state type:
  ///
  /// ```dart
  /// ViewStateBuilder.multi(
  ///   listenables: () => CombinedState(
  ///     user: userNotifier.watch,
  ///     profile: profileNotifier.watch,
  ///   ),
  ///   dataBuilder: (context, state, child) {
  ///     return Text(state.user.data.toString());
  ///   },
  /// );
  /// ```
  ///
  /// {@endtemplate}
  const factory ViewStateBuilder.multi({
    Key? key,
    required MultiStateListenables<T> listenables,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    ErrorStateBuilder? errorBuilder,
    LoadingStateBuilder? loadingBuilder,
    EmptyStateBuilder? emptyBuilder,
    RebuildWhen<T>? rebuildWhen,
    bool isSliver,
    Widget? child,
  }) = _MultiViewStateBuilder<T>;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties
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
        ObjectFlagProperty<EmptyStateBuilder?>.has(
          'emptyBuilder',
          emptyBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<ErrorStateBuilder?>.has(
          'errorBuilder',
          errorBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<DataStateBuilder<T>>.has('dataBuilder', dataBuilder),
      )
      ..add(
        DiagnosticsProperty<bool>('isSliver', isSliver, defaultValue: false),
      )
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }

  /// The public widget name used in diagnostics.
  String get debugWidgetName => 'ViewStateBuilder<$T>';
}
