import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart'
    show MultiViewStateEngine, MultiViewStateAggregate, MultiViewStateUtils;
import 'package:change_notifier_kit/src/state/type_defs/state_callbacks.dart';
import 'package:change_notifier_kit/src/state/widgets/state_engine.dart';
import 'package:change_notifier_kit/src/view_state/notifiers/view_state_notifier.dart';
import 'package:change_notifier_kit/src/view_state/states/view_states.dart';
import 'package:change_notifier_kit/src/view_state/type_defs/view_state_callbacks.dart';
import 'package:change_notifier_kit/src/view_state/utils/view_state_widget_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'multi_view_state_consumer.dart';
part 'view_state_consumer_base.dart';
part 'view_state_consumer_impl.dart';
part 'view_state_consumer_of.dart';

/// {@template change_notifier_kit.view_state_consumer}
/// A widget that combines listening to and building based on the specific
/// [ViewState] of a [ViewStateNotifier].
///
/// The [ViewStateConsumer] can build UI and perform side effects in response
/// to different view states such as `InitialState`, `LoadingState`,
/// `DataState<T>`, `EmptyState`, and `ErrorState`.
///
/// If the user does not supply a builder for an optional state, the corresponding widget from the
/// `ViewStateWidgetsProvider` inherited widget will be used.
///
/// - Use [ViewStateConsumer] to build UI and listen to a single view-state notifier.
/// - Use [ViewStateConsumer.of] to retrieve a view-state notifier from the widget tree.
/// - Use [ViewStateConsumer.multi] to build UI and listen to multiple view-state
///   notifiers.
///
///
/// ### Example Usage:
/// ```dart
/// ViewStateConsumer(
///   listenable: myViewStateNotifier,
///   dataBuilder: (context, data, child) {
///     return ...;
///   },
///   loadingBuilder: (context, details) {
///     return ...;
///   },
///   dataStateListener: (context, data) {
///     // Handle the data state.
///   },
/// );
/// ```
///
/// If the view-state notifier is available in the widget tree (e.g., exposed through
/// `Provider`), you can use [ViewStateConsumer.of] to retrieve it:
///
/// ```dart
/// ViewStateConsumer.of<MyViewStateNotifier, DataType>(
///   dataBuilder: (context, data, child) {
///     return ...;
///   },
///   loadingBuilder: (context, details) {
///     return ...;
///   },
/// );
/// ```
///
/// ### Using Multiple View-State Notifiers
///
/// Use [ViewStateConsumer.multi] when the UI depends on multiple
/// view-state notifiers. Their values are read through `.watch` and
/// automatically tracked by ChangeNotifierKit.
///
/// ```dart
/// ViewStateConsumer.multi(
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
///   dataStateListener: (context, state) {
///     // Handle the combined data state.
///   },
/// );
/// ```
///
/// The data builder and data listener are invoked only when all watched
/// view-state notifiers are in [DataState]. The combined value returned by
/// [listenables] is passed unchanged to both callbacks, preserving its original
/// type. Each value is a [ViewState], and its `.data` getter provides the
/// underlying data.
///
/// See [ViewStateConsumer.multi] for details on building UI and handling
/// callbacks for multiple view-state notifiers.
///
/// ### Message localization
///
/// Messages in loading and empty states, and error messages, can be plain text
/// or localization keys. Configure `ViewStateWidgetsProvider.messageResolver`
/// to resolve these messages into localized text. ChangeNotifierKit resolves them
/// before passing them to the corresponding builder or listener callback. If
/// no resolver handles a message, the original message is used. Resolving
/// messages does not modify the stored view state or its original error
/// information.
/// {@endtemplate}
abstract class ViewStateConsumer<T> extends StatefulWidget {
  const ViewStateConsumer.base({
    super.key,
    required this.dataBuilder,
    this.initialBuilder,
    this.loadingBuilder,
    this.emptyBuilder,
    this.errorBuilder,
    this.initialStateListener,
    this.loadingStateListener,
    this.emptyStateListener,
    this.errorStateListener,
    this.dataStateListener,
    this.callListenerOnInit = false,
    this.isSliver = false,
    this.child,
  });

  /// {@macro change_notifier_kit.view_state.initial_builder}
  final InitialStateBuilder? initialBuilder;

  /// {@macro change_notifier_kit.view_state.loading_builder}
  final LoadingStateBuilder? loadingBuilder;

  /// {@macro change_notifier_kit.view_state.empty_builder}
  final EmptyStateBuilder? emptyBuilder;

  /// {@macro change_notifier_kit.view_state.error_builder}
  final ErrorStateBuilder? errorBuilder;

  /// {@macro change_notifier_kit.view_state.data_builder}
  final DataStateBuilder<T> dataBuilder;

  /// {@macro change_notifier_kit.view_state.initial_listener}
  final InitialStateListener? initialStateListener;

  /// {@macro change_notifier_kit.view_state.loading_listener}
  final LoadingStateListener? loadingStateListener;

  /// {@macro change_notifier_kit.view_state.empty_listener}
  final EmptyStateListener? emptyStateListener;

  /// {@macro change_notifier_kit.view_state.error_listener}
  final ErrorStateListener? errorStateListener;

  /// {@macro change_notifier_kit.view_state.data_listener}
  final DataStateListener<T>? dataStateListener;

  /// {@macro change_notifier_kit.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  /// {@macro change_notifier_kit.view_state.is_sliver}
  final bool isSliver;

  /// {@macro change_notifier_kit.view_state_builder.child}
  final Widget? child;

  /// {@macro change_notifier_kit.view_state_consumer}
  ///
  /// Listens to the supplied [ViewStateNotifier] and builds the corresponding UI.
  const factory ViewStateConsumer({
    Key? key,
    required ViewStateNotifier<T> listenable,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    LoadingStateBuilder? loadingBuilder,
    EmptyStateBuilder? emptyBuilder,
    ErrorStateBuilder? errorBuilder,
    InitialStateListener? initialStateListener,
    LoadingStateListener? loadingStateListener,
    EmptyStateListener? emptyStateListener,
    ErrorStateListener? errorStateListener,
    DataStateListener<T>? dataStateListener,
    RebuildWhen<ViewState<T>>? rebuildWhen,
    ListenWhen<ViewState<T>>? listenWhen,
    bool callListenerOnInit,
    bool isSliver,
    Widget? child,
  }) = _ViewStateConsumer<T>;

  /// {@template change_notifier_kit.multi_view_state_consumer.description}
  /// A widget that builds its UI and listens to multiple view-state notifiers
  /// using their combined ViewState.
  /// {@endtemplate}
  ///
  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@macro change_notifier_kit.multi_view_state.aggregation}
  ///
  /// {@template change_notifier_kit.multi_view_state_consumer.details}
  ///
  /// ### Parameters
  ///
  /// - **[listenables]** — Builds the combined state from one or more view-state
  ///   notifiers through `.watch`.
  /// - **[initialBuilder]** — Builds the UI for the initial state. Receives the
  ///   context.
  /// - **[loadingBuilder]** — Builds the UI for the loading state. Receives the
  ///   context and `LoadingStateDetails` (message and progress).
  /// - **[emptyBuilder]** — Builds the UI for the empty state. Receives the
  ///   context and `EmptyStateDetails` (message).
  /// - **[errorBuilder]** — Builds the UI for the error state. Receives the
  ///   context and `ErrorStateDetails` (error information, original error, stack
  ///   trace, and optional retry callback). The retry callback retries all
  ///   errored notifiers that support retrying.
  /// - **[dataBuilder]** — Builds the UI when all watched notifiers are in
  ///   [DataState]. Receives the context, the combined value returned by
  ///   [listenables], and the optional [child].
  /// - **[initialStateListener]** — Handles the combined initial state and
  ///   receives the context.
  /// - **[loadingStateListener]** — Handles the combined loading state. Receives
  ///   the context and `LoadingStateDetails` (first loading message and average
  ///   of available progress values).
  /// - **[emptyStateListener]** — Handles the combined empty state. Receives the
  ///   context and `EmptyStateDetails` (first empty-state message).
  /// - **[errorStateListener]** — Handles the combined error state. Receives the
  ///   context and `ErrorStateDetails` (error information, original error, stack
  ///   trace, and optional retry callback).
  /// - **[dataStateListener]** — Handles the combined data state. Receives the
  ///   context and the exact value returned by [listenables].
  /// - **[rebuildWhen]** — Controls whether the widget rebuilds when the
  ///   combined state changes.
  /// - **[listenWhen]** — Controls whether the listener is called when the
  ///   combined state changes.
  /// - **[callListenerOnInit]** — Determines whether the listener is called
  ///   after initialization.
  /// - **[isSliver]** — Whether the default state widgets from
  ///   `ViewStateWidgetsProvider` should use sliver-compatible layouts.
  ///   Defaults to `false`.
  /// - **[child]** — An optional prebuilt widget passed to [dataBuilder] for
  ///   reuse.
  ///
  /// **Note:** If a builder for a particular state is not provided, ChangeNotifierKit
  /// uses the corresponding default widget from [ViewStateWidgetsProvider].
  ///
  /// ### Usage
  ///
  /// A record can be used when combining view-state notifiers of different types:
  ///
  /// ```dart
  /// ViewStateConsumer.multi(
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
  ///   dataStateListener: (context, state) {
  ///     // Handle the combined data state.
  ///   },
  /// );
  /// ```
  ///
  /// A list can be used when the combined state should be a list:
  ///
  /// ```dart
  /// ViewStateConsumer.multi(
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
  ///   dataStateListener: (context, state) {
  ///     // Handle the combined list.
  ///   },
  /// );
  /// ```
  ///
  /// A custom object can be used when you want a dedicated combined state type:
  ///
  /// ```dart
  /// ViewStateConsumer.multi(
  ///   listenables: () => CombinedState(
  ///     user: userNotifier.watch,
  ///     profile: profileNotifier.watch,
  ///   ),
  ///   dataBuilder: (context, state, child) {
  ///     return Text(state.user.data.toString());
  ///   },
  ///   dataStateListener: (context, state) {
  ///     // Handle the combined state.
  ///   },
  /// );
  /// ```
  /// ### Resolving Listenables from Provider
  ///
  /// When listenables are exposed through providers from the `provider`
  /// package, use `of<T>().watch` inside the `listenables` callback to
  /// resolve and watch them.
  ///
  /// This also tracks the provider dependency, so the collection is
  /// re-evaluated when the provider dependency changes, such as when
  /// a provider supplies a different notifier.
  ///
  /// ```dart
  /// ViewStateListener.multi(
  ///   listenables: () => (
  ///     user: of<UserNotifier>().watch,
  ///     profile: of<ProfilesNotifier>().watch,
  ///   ),
  ///   dataBuilder: (context, state, child) {
  ///     return Text(state.user.data.toString());
  ///   },
  ///   dataStateListener: (context, state) {
  ///     // state.user.data
  ///     // state.profile.data
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  /// {@endtemplate}
  const factory ViewStateConsumer.multi({
    Key? key,
    required MultiStateListenables<T> listenables,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    LoadingStateBuilder? loadingBuilder,
    EmptyStateBuilder? emptyBuilder,
    ErrorStateBuilder? errorBuilder,
    InitialStateListener? initialStateListener,
    LoadingStateListener? loadingStateListener,
    EmptyStateListener? emptyStateListener,
    ErrorStateListener? errorStateListener,
    DataStateListener<T>? dataStateListener,
    RebuildWhen<T>? rebuildWhen,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    bool isSliver,
    Widget? child,
  }) = _MultiViewStateConsumer<T>;

  /// {@macro change_notifier_kit.view_state_widget.of}
  ///
  /// ```dart
  /// ViewStateConsumer.of<MyViewStateNotifier, User>(
  ///   dataBuilder: (context, user, child) => Text(user.name),
  ///   dataStateListener: (context, user) {
  ///     // Handle the data state.
  ///   },
  /// )
  /// ```
  static ViewStateConsumer<T> of<P extends ViewStateNotifier<T>, T>({
    Key? key,
    required DataStateBuilder<T> dataBuilder,
    InitialStateBuilder? initialBuilder,
    LoadingStateBuilder? loadingBuilder,
    EmptyStateBuilder? emptyBuilder,
    ErrorStateBuilder? errorBuilder,
    InitialStateListener? initialStateListener,
    LoadingStateListener? loadingStateListener,
    EmptyStateListener? emptyStateListener,
    ErrorStateListener? errorStateListener,
    DataStateListener<T>? dataStateListener,
    RebuildWhen<ViewState<T>>? rebuildWhen,
    ListenWhen<ViewState<T>>? listenWhen,
    bool callListenerOnInit = false,
    bool isSliver = false,
    Widget? child,
  }) {
    return _ViewStateConsumerOf<P, T>(
      key: key,
      dataBuilder: dataBuilder,
      initialBuilder: initialBuilder,
      loadingBuilder: loadingBuilder,
      emptyBuilder: emptyBuilder,
      errorBuilder: errorBuilder,
      initialStateListener: initialStateListener,
      loadingStateListener: loadingStateListener,
      emptyStateListener: emptyStateListener,
      errorStateListener: errorStateListener,
      dataStateListener: dataStateListener,
      rebuildWhen: rebuildWhen,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      isSliver: isSliver,
      child: child,
    );
  }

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
        ObjectFlagProperty<InitialStateListener?>.has(
          'initialStateListener',
          initialStateListener,
        ),
      )
      ..add(
        ObjectFlagProperty<LoadingStateListener?>.has(
          'loadingStateListener',
          loadingStateListener,
        ),
      )
      ..add(
        ObjectFlagProperty<EmptyStateListener?>.has(
          'emptyStateListener',
          emptyStateListener,
        ),
      )
      ..add(
        ObjectFlagProperty<ErrorStateListener?>.has(
          'errorStateListener',
          errorStateListener,
        ),
      )
      ..add(
        ObjectFlagProperty<DataStateListener<T>?>.has(
          'dataStateListener',
          dataStateListener,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'callListenerOnInit',
          callListenerOnInit,
          defaultValue: false,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('isSliver', isSliver, defaultValue: false),
      )
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }

  /// The public widget name used in diagnostics.
  String get debugWidgetName => 'ViewStateConsumer<$T>';
}
