import 'package:change_notifier_kit/change_notifier_kit.dart' as core;
import 'package:change_notifier_kit/change_notifier_kit_base.dart'
    show MultiViewStateAggregateSnapshot;
// ignore: implementation_imports
import 'package:change_notifier_kit/src/internals.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider_kit/src/integration/provider_resolver.dart';
import 'package:provider_kit/src/state/multi_state/provider_multi_state_diagnostics.dart';
import 'package:provider_kit/src/view_state/widgets/view_state_widget_delegate.dart';

part 'view_state_consumer_base.dart';
part 'view_state_consumer_impl.dart';
part 'view_state_consumer_multi.dart';
part 'view_state_consumer_of.dart';

/// {@macro change_notifier_kit.view_state_consumer}
///
/// {@template provider_kit.view_state_consumer.of}
///
/// If the view-state listenable is available in the widget tree (e.g.,
/// exposed through `Provider`), you can use [ViewStateConsumer.of] to
/// retrieve it:
///
/// ```dart
/// ViewStateConsumer.of<UserNotifier, User>(
///   dataBuilder: (context, user, child) {
///     return UserProfile(user: user);
///   },
///   dataStateListener: (context, user) {
///     // React to user data changes.
///   },
/// );
/// ```
///
/// {@endtemplate}
///
/// {@macro change_notifier_kit.view_state_consumer.multi.short}
///
/// {@template provider_kit.view_state_consumer.multi.provider.short}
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
/// ViewStateConsumer.multi(
///   listenables: () => (
///     user: of<UserNotifier>().watch,
///     profile: of<ProfileNotifier>().watch,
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
/// {@endtemplate}
///
/// {@macro change_notifier_kit.view_state_consumer.message_localization}
abstract class ViewStateConsumer<T> extends StatefulWidget {
  @internal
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
  final core.InitialStateBuilder? initialBuilder;

  /// {@macro change_notifier_kit.view_state.loading_builder}
  final core.LoadingStateBuilder? loadingBuilder;

  /// {@macro change_notifier_kit.view_state.empty_builder}
  final core.EmptyStateBuilder? emptyBuilder;

  /// {@macro change_notifier_kit.view_state.error_builder}
  final core.ErrorStateBuilder? errorBuilder;

  /// {@macro change_notifier_kit.view_state.data_builder}
  final core.DataStateBuilder<T> dataBuilder;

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

  /// {@macro change_notifier_kit.view_state.is_sliver}
  final bool isSliver;

  /// {@macro change_notifier_kit.view_state_builder.child}
  final Widget? child;

  /// {@macro change_notifier_kit.view_state_consumer}
  /// {@macro provider_kit.view_state_consumer.of}
  /// {@macro change_notifier_kit.view_state_consumer.multi.short}
  /// {@macro provider_kit.view_state_consumer.multi.provider.short}
  /// {@macro change_notifier_kit.view_state_consumer.message_localization}
  const factory ViewStateConsumer({
    Key? key,
    required core.ViewStateListenable<T> listenable,
    required core.DataStateBuilder<T> dataBuilder,
    core.InitialStateBuilder? initialBuilder,
    core.LoadingStateBuilder? loadingBuilder,
    core.EmptyStateBuilder? emptyBuilder,
    core.ErrorStateBuilder? errorBuilder,
    core.InitialStateListener? initialStateListener,
    core.LoadingStateListener? loadingStateListener,
    core.EmptyStateListener? emptyStateListener,
    core.ErrorStateListener? errorStateListener,
    core.DataStateListener<T>? dataStateListener,
    core.RebuildWhen<core.ViewState<T>>? rebuildWhen,
    core.ListenWhen<core.ViewState<T>>? listenWhen,
    bool callListenerOnInit,
    bool isSliver,
    Widget? child,
  }) = _ViewStateConsumer<T>;

  /// {@macro change_notifier_kit.view_state_consumer.description}
  ///
  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@macro change_notifier_kit.multi_view_state.aggregation}
  ///
  /// {@macro change_notifier_kit.view_state_consumer.details}
  ///
  /// {@macro provider_kit.view_state_consumer.multi.provider.short}
  const factory ViewStateConsumer.multi({
    Key? key,
    required core.MultiStateListenables<T> listenables,
    required core.DataStateBuilder<T> dataBuilder,
    core.InitialStateBuilder? initialBuilder,
    core.LoadingStateBuilder? loadingBuilder,
    core.EmptyStateBuilder? emptyBuilder,
    core.ErrorStateBuilder? errorBuilder,
    core.InitialStateListener? initialStateListener,
    core.LoadingStateListener? loadingStateListener,
    core.EmptyStateListener? emptyStateListener,
    core.ErrorStateListener? errorStateListener,
    core.DataStateListener<T>? dataStateListener,
    core.RebuildWhen<T>? rebuildWhen,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    bool isSliver,
    Widget? child,
  }) = _MultiViewStateConsumer<T>;

  /// {@macro provider_kit.view_state_consumer.of}
  static ViewStateConsumer<T> of<P extends core.ViewStateListenable<T>, T>({
    Key? key,
    required core.DataStateBuilder<T> dataBuilder,
    core.InitialStateBuilder? initialBuilder,
    core.LoadingStateBuilder? loadingBuilder,
    core.EmptyStateBuilder? emptyBuilder,
    core.ErrorStateBuilder? errorBuilder,
    core.InitialStateListener? initialStateListener,
    core.LoadingStateListener? loadingStateListener,
    core.EmptyStateListener? emptyStateListener,
    core.ErrorStateListener? errorStateListener,
    core.DataStateListener<T>? dataStateListener,
    core.RebuildWhen<core.ViewState<T>>? rebuildWhen,
    core.ListenWhen<core.ViewState<T>>? listenWhen,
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
        ObjectFlagProperty<core.InitialStateBuilder?>.has(
          'initialBuilder',
          initialBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<core.LoadingStateBuilder?>.has(
          'loadingBuilder',
          loadingBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<core.EmptyStateBuilder?>.has(
          'emptyBuilder',
          emptyBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<core.ErrorStateBuilder?>.has(
          'errorBuilder',
          errorBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<core.DataStateBuilder<T>>.has(
          'dataBuilder',
          dataBuilder,
        ),
      )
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
      )
      ..add(
        DiagnosticsProperty<bool>('isSliver', isSliver, defaultValue: false),
      )
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }

  /// The public widget name used in diagnostics.
  String get debugWidgetName => 'ViewStateConsumer<$T>';
}