// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'package:change_notifier_kit/change_notifier_kit.dart' as core;
import 'package:change_notifier_kit/change_notifier_kit_base.dart';
import 'package:change_notifier_kit/src/internals.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:nested/nested.dart';
import 'package:provider_kit/src/integration/provider_resolver.dart';
import 'package:provider_kit/src/state/multi_state/provider_multi_state_diagnostics.dart';
import 'package:provider_kit/src/view_state/widgets/view_state_widget_delegate.dart';

part 'view_state_listener_base.dart';
part 'view_state_listener_impl.dart';
part 'view_state_listener_multi.dart';
part 'view_state_listener_of.dart';

/// {@macro change_notifier_kit.view_state_listener}
///
/// {@template provider_kit.view_state_listener.of}
///
/// If the view-state listenable is available in the widget tree (e.g.,
/// exposed through `Provider`), you can use [ViewStateListener.of] to
/// retrieve it:
///
/// ```dart
/// ViewStateListener.of<MyViewStateListenable, MyData>(
///   loadingStateListener: (context, details) {
///     // Use details.message and details.progress.
///   },
///   dataStateListener: (context, data) {
///     // Handle data state.
///   },
///   child: const MyPage(),
/// );
/// ```
///
/// {@endtemplate}
///
/// {@macro change_notifier_kit.view_state_listener.multi.short}
///
/// {@template provider_kit.view_state_listener.multi.provider.short}
///
/// #### Resolving View-State Listenables from Provider
///
/// When view-state listenables are exposed through providers, use `of<T>()`
/// inside the `listenables` callback to resolve and watch them.
///
/// This also tracks the provider dependencies. When a provider supplies a
/// different listenable, the `listenables` callback is re-evaluated to resolve
/// the listenables again.
///
/// ```dart
/// ViewStateListener.multi(
///   listenables: () => (
///     user: of<UserNotifier>().watch,
///     profile: of<ProfileNotifier>().watch,
///   ),
///   dataStateListener: (context, state) {
///     // state.user.data
///     // state.profile.data
///   },
///   child: const MyPage(),
/// );
/// ```
///
/// {@endtemplate}
///
/// {@macro change_notifier_kit.view_state_listener.message_localization}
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

  /// {@macro change_notifier_kit.view_state.initial_listener}
  final core.InitialStateListener? initialStateListener;

  /// {@macro change_notifier_kit.view_state.loading_listener}
  final core.LoadingStateListener? loadingStateListener;

  /// {@macro change_notifier_kit.view_state.empty_listener}
  final core.EmptyStateListener? emptyStateListener;

  /// {@macro change_notifier_kit.view_state.error_listener}
  final core.ErrorStateListener? errorStateListener;

  /// {@macro change_notifier_kit.view_state.data_listener}
  final core.DataStateListener<T>? dataStateListener;

  /// {@macro change_notifier_kit.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  /// {@macro change_notifier_kit.view_state_listener}
  /// {@macro provider_kit.view_state_listener.of}
  /// {@macro change_notifier_kit.view_state_listener.multi.short}
  /// {@macro provider_kit.view_state_listener.multi.provider.short}
  /// {@macro change_notifier_kit.view_state_listener.message_localization}
  const factory ViewStateListener({
    Key? key,
    required core.ViewStateListenable<T> listenable,
    core.InitialStateListener? initialStateListener,
    core.LoadingStateListener? loadingStateListener,
    core.EmptyStateListener? emptyStateListener,
    core.ErrorStateListener? errorStateListener,
    core.DataStateListener<T>? dataStateListener,
    core.ListenWhen<core.ViewState<T>>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _ViewStateListener<T>;

  /// {@macro change_notifier_kit.multi_view_state_listener.description}
  ///
  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@macro change_notifier_kit.multi_view_state.aggregation}
  ///
  /// {@macro change_notifier_kit.multi_view_state_listener.details}
  ///
  /// {@macro provider_kit.view_state_listener.multi.provider.short}
  const factory ViewStateListener.multi({
    Key? key,
    required core.MultiStateListenables<T> listenables,
    core.InitialStateListener? initialStateListener,
    core.LoadingStateListener? loadingStateListener,
    core.EmptyStateListener? emptyStateListener,
    core.ErrorStateListener? errorStateListener,
    core.DataStateListener<T>? dataStateListener,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _MultiViewStateListener<T>;

  /// {@macro provider_kit.view_state_listener.of}
  static ViewStateListener<T> of<P extends core.ViewStateListenable<T>, T>({
    Key? key,
    core.InitialStateListener? initialStateListener,
    core.LoadingStateListener? loadingStateListener,
    core.EmptyStateListener? emptyStateListener,
    core.ErrorStateListener? errorStateListener,
    core.DataStateListener<T>? dataStateListener,
    core.ListenWhen<core.ViewState<T>>? listenWhen,
    bool callListenerOnInit = false,
    Widget? child,
  }) {
    return _ViewStateListenerOf<P, T>(
      key: key,
      initialStateListener: initialStateListener,
      loadingStateListener: loadingStateListener,
      emptyStateListener: emptyStateListener,
      errorStateListener: errorStateListener,
      dataStateListener: dataStateListener,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties
      ..add(
        ObjectFlagProperty<core.InitialStateListener?>.has(
          'initialStateListener',
          initialStateListener,
        ),
      )
      ..add(
        ObjectFlagProperty<core.LoadingStateListener?>.has(
          'loadingStateListener',
          loadingStateListener,
        ),
      )
      ..add(
        ObjectFlagProperty<core.EmptyStateListener?>.has(
          'emptyStateListener',
          emptyStateListener,
        ),
      )
      ..add(
        ObjectFlagProperty<core.ErrorStateListener?>.has(
          'errorStateListener',
          errorStateListener,
        ),
      )
      ..add(
        ObjectFlagProperty<core.DataStateListener<T>?>.has(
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
