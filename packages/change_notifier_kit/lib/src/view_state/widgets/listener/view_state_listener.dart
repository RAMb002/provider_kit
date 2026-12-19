import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart'
    show MultiViewStateEngine, MultiViewStateUtils;
import 'package:change_notifier_kit/src/state/type_defs/state_callbacks.dart';
import 'package:change_notifier_kit/src/state/widgets/state_engine.dart';
import 'package:change_notifier_kit/src/view_state/base/view_state_listenable.dart';
import 'package:change_notifier_kit/src/view_state/multi_view_state/multi_view_state_snapshot.dart';
import 'package:change_notifier_kit/src/view_state/states/view_states.dart';
import 'package:change_notifier_kit/src/view_state/type_defs/view_state_callbacks.dart';
import 'package:change_notifier_kit/src/view_state/utils/view_state_widget_utils.dart';
import 'package:change_notifier_kit/src/view_state/widgets/view_state_widget_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:nested/nested.dart';

part 'multi_view_state_listener.dart';
part 'view_state_listener_base.dart';
part 'view_state_listener_impl.dart';

/// {@template change_notifier_kit.view_state_listener}
/// A widget that listens to changes in a [ViewStateListenable] and triggers
/// callbacks based on the specific [ViewState].
///
/// The [ViewStateListener] is used to perform actions in response to different
/// view states such as `InitialState`, `LoadingState`, `DataState<DataType>`,
/// `EmptyState`, and `ErrorState`. It ensures that the appropriate callback
/// is called based on the current view state.
///
/// ### Example Usage:
/// ```dart
/// ViewStateListener<MyData>(
///   listenable: myViewStateListenable, // Required
///   callListenerOnInit: false, // Optional; defaults to false
///   listenWhen: (previous, current) => previous != current, // Optional
///   initialStateListener: (context) {
///     // Handle initial state.
///   },
///   loadingStateListener: (context, details) {
///     final message = details.message;
///     final progress = details.progress;
///   },
///   emptyStateListener: (context, details) {
///     final message = details.message;
///   },
///   errorStateListener: (context, details) {
///     final errorInfo = details.errorInfo;
///     final error = details.error;
///     final stackTrace = details.stackTrace;
///     final onRetry = details.onRetry;
///   },
///   dataStateListener: (context, data) {
///     // Handle data state.
///   },
///   child: const MyPage(),
/// );
/// ```
/// {@endtemplate}
///
/// {@template change_notifier_kit.view_state_listener.multi.short}
///
/// ### Listening to Multiple View-State Listenables
///
/// Use [ViewStateListener.multi] when a listener depends on multiple
/// view-state listenables. Their values are read through `.watch` and
/// automatically tracked.
///
/// ```dart
/// ViewStateListener.multi(
///   listenables: () => (
///     user: userNotifier.watch,
///     profile: profileNotifier.watch,
///   ),
///   dataStateListener: (context, state) {
///     // state.user.data
///     // state.profile.data
///   },
///   child: const MyPage(),
/// );
/// ```
///
/// The `dataStateListener` receives the combined value returned by the
/// `listenables` callback. Each value is a [ViewState] whose `.data` getter
/// provides the contained data when it is in the data state.
///
/// {@endtemplate}
///
/// See [ViewStateListener.multi] for details on listening to multiple
/// view-state listenables and handling their combined state.
///
/// {@template change_notifier_kit.view_state_listener.message_localization}
///
/// ### Message localization
///
/// Messages in loading and empty states, and error messages, can be plain
/// text or localization keys. Configure
/// `ViewStateWidgetDefaults.messageResolver` to resolve these messages into
/// localized text. Messages are resolved before being passed to the
/// corresponding listener callback. If no resolver handles a message, the
/// original message is used. Resolving messages does not modify the stored
/// view state or its original error information.
///
/// {@endtemplate}
abstract class ViewStateListener<T> extends SingleChildStatefulWidget {
  @internal
  const ViewStateListener.base({
    super.key,
    this.initialStateListener,
    this.loadingStateListener,
    this.emptyStateListener,
    this.errorStateListener,
    this.dataStateListener,
    this.callListenerOnInit = false,
    super.child,
  });

  /// {@template change_notifier_kit.view_state.initial_listener}
  /// Called when the view state is in [InitialState].
  ///
  /// The callback receives the current [BuildContext].
  /// {@endtemplate}
  final InitialStateListener? initialStateListener;

  /// {@template change_notifier_kit.view_state.loading_listener}
  /// Called when the view state is in [LoadingState].
  ///
  /// The callback receives the current [BuildContext] and a
  /// LoadingStateDetails` object containing the loading message and progress.
  /// {@endtemplate}
  final LoadingStateListener? loadingStateListener;

  /// {@template change_notifier_kit.view_state.empty_listener}
  /// Called when the view state is in [EmptyState].
  ///
  /// The callback receives the current [BuildContext] and an
  /// `EmptyStateDetails` object containing the empty-state message.
  /// {@endtemplate}
  final EmptyStateListener? emptyStateListener;

  /// {@template change_notifier_kit.view_state.error_listener}
  /// Called when the view state is in [ErrorState].
  ///
  /// The callback receives the current [BuildContext] and an
  /// `ErrorStateDetails` object containing the error information, original
  /// error, stack trace, and optional retry callback.
  /// {@endtemplate}
  final ErrorStateListener? errorStateListener;

  /// {@template change_notifier_kit.view_state.data_listener}
  /// Called when the view state is in [DataState].
  ///
  /// The callback receives the current [BuildContext] and the data contained
  /// in the [DataState].
  /// {@endtemplate}
  final DataStateListener<T>? dataStateListener;

  /// {@macro change_notifier_kit.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  /// {@macro change_notifier_kit.view_state_listener}
  /// {@macro change_notifier_kit.view_state_listener.multi.short}
  /// {@macro change_notifier_kit.view_state_listener.message_localization}
  const factory ViewStateListener({
    Key? key,
    required ViewStateListenable<T> listenable,
    InitialStateListener? initialStateListener,
    LoadingStateListener? loadingStateListener,
    EmptyStateListener? emptyStateListener,
    ErrorStateListener? errorStateListener,
    DataStateListener<T>? dataStateListener,
    ListenWhen<ViewState<T>>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _ViewStateListener<T>;

  /// {@template change_notifier_kit.multi_view_state_listener.description}
  /// A widget that listens to multiple view-state listenables and handles
  /// their combined [ViewState].
  /// {@endtemplate}
  ///
  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@macro change_notifier_kit.multi_view_state.aggregation}
  ///
  /// {@template change_notifier_kit.multi_view_state_listener.details}
  /// ### Parameters
  ///
  /// - **[listenables]** — Builds the combined state from one or more
  ///   view-state listenables through `.watch`.
  /// - **[errorStateListener]** — Handles the combined error state. Receives
  ///   the context and `ErrorStateDetails` (error information, original error,
  ///   stack trace, and optional retry callback). The retry callback retries
  ///   all errored listenables that support retrying.
  /// - **[initialStateListener]** — Handles the combined initial state and
  ///   receives the context.
  /// - **[loadingStateListener]** — Handles the combined loading state.
  ///   Receives the context and `LoadingStateDetails` (first loading message
  ///   and average of available progress values).
  /// - **[emptyStateListener]** — Handles the combined empty state. Receives
  ///   the context and `EmptyStateDetails` (first empty-state message).
  /// - **[dataStateListener]** — Handles the combined data state. Receives
  ///   the context and the exact value returned by [listenables].
  /// - **[listenWhen]** — Controls whether the listener is called when the
  ///   combined state changes.
  /// - **[callListenerOnInit]** — Determines whether the listener is called
  ///   after initialization.
  /// - **[child]** — The required child widget displayed by this listener.
  ///
  /// ### Usage
  ///
  /// A record can be used when combining view-state listenables of different
  /// types:
  ///
  /// ```dart
  /// ViewStateListener.multi(
  ///   listenables: () => (
  ///     user: userNotifier.watch,
  ///     profile: profileNotifier.watch,
  ///     settings: settingsNotifier.watch,
  ///   ),
  ///   dataStateListener: (context, state) {
  ///     // state.user.data
  ///     // state.profile.data
  ///     // state.settings.data
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  ///
  /// A list can be used when the combined state should be a list:
  ///
  /// ```dart
  /// ViewStateListener.multi(
  ///   listenables: () => [
  ///     firstNotifier.watch,
  ///     secondNotifier.watch,
  ///   ],
  ///   dataStateListener: (context, state) {
  ///     // Handle the combined list.
  ///   },
  /// );
  /// ```
  ///
  /// A custom object can be used when you want a dedicated combined state
  /// type:
  ///
  /// ```dart
  /// ViewStateListener.multi(
  ///   listenables: () => CombinedState(
  ///     user: userNotifier.watch,
  ///     profile: profileNotifier.watch,
  ///   ),
  ///   dataStateListener: (context, state) {
  ///     // Handle the combined state.
  ///   },
  /// );
  /// ```
  ///
  /// {@endtemplate}
  const factory ViewStateListener.multi({
    Key? key,
    required MultiStateListenables<T> listenables,
    InitialStateListener? initialStateListener,
    LoadingStateListener? loadingStateListener,
    EmptyStateListener? emptyStateListener,
    ErrorStateListener? errorStateListener,
    DataStateListener<T>? dataStateListener,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _MultiViewStateListener<T>;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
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
      );
  }

  /// The public widget name used in diagnostics and assertions.
  String get debugWidgetName => 'ViewStateListener<$T>';
}
