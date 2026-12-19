// ignore_for_file: invalid_use_of_internal_member

import 'package:change_notifier_kit/change_notifier_kit.dart' as core;
// ignore: implementation_imports
import 'package:change_notifier_kit/src/internals.dart'
    show
        MultiStateEngine,
        StateListenerDelegate,
        MultiStateListenerDelegate;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:nested/nested.dart';
import 'package:provider_kit/src/integration/provider_resolver.dart';
import 'package:provider_kit/src/state/multi_state/provider_multi_state_diagnostics.dart';
import 'package:provider_kit/src/state/type_defs/state_callbacks.dart'
    show SelectStateListenable;

part 'state_listener_base.dart';
part 'state_listener_impl.dart';
part 'state_listener_multi.dart';
part 'state_listener_of.dart';
part 'state_listener_select.dart';

/// {@macro change_notifier_kit.stateListener}
///
/// {@template provider_kit.state_listener.variants}
///
/// - Use [StateListener.of] to resolve a listenable from the widget tree.
/// - Use [StateListener.select] to select a nested StateListenable from a provider.
/// - Use [StateListener.multi] to listen to and combine state from multiple listenables.
///
/// If the listenable is available in the widget tree (e.g., exposed through
/// a provider from the `provider` package), you can use [StateListener.of]
/// to retrieve and listen to it:
///
/// ```dart
/// StateListener.of<MyStateListenable, MyState>(
///   listener: (context, state) {
///     // Perform side effects in response to state changes.
///   },
///   child: SomeWidget(),
/// );
/// ```
/// When the provided object exposes a nested listenable, use
/// [StateListener.select] instead. The selector is reevaluated when the
/// provided object notifies its dependents. If the selected listenable has
/// been replaced, the listener automatically switches to the new instance:
///
/// ```dart
/// StateListener.select(
///   selector: (MyNotifier notifier) => notifier.saveMutation,
///   listener: (context, state) {
///     // React to mutation state changes.
///   },
///   child: const MyPage(),
/// );
/// ```
/// {@endtemplate}
/// {@macro change_notifier_kit.state_listener.multi}
/// {@macro provider_kit.state_widget.multi.resolve_providers}
///
/// {@macro provider_kit.state_listener.multi}

abstract class StateListener<T> extends SingleChildStatefulWidget {
  @internal
  const StateListener.base({
    super.key,
    this.listenWhen,
    this.callListenerOnInit = false,
    super.child,
  });

  /// {@macro change_notifier_kit.state_listener.listen_when}
  final core.ListenWhen<T>? listenWhen;

  /// {@macro change_notifier_kit.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  /// {@macro change_notifier_kit.stateListener}
  /// {@macro provider_kit.state_listener.variants}
  /// {@macro change_notifier_kit.state_listener.multi}
  /// {@macro provider_kit.state_widget.multi.resolve_providers}
  ///
  /// {@macro provider_kit.state_listener.multi}
  const factory StateListener({
    Key? key,
    required core.StateListenable<T> listenable,
    required core.ListenerCallback<T> listener,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _StateListener<T>;

  /// {@macro change_notifier_kit.state_listener.multi}
  ///
  /// {@template provider_kit.state_widget.multi.resolve_providers}
  ///
  /// ### Resolving Listenables from Provider
  ///
  /// When listenables are exposed through providers from the `provider`
  /// package, use `of<T>().watch` inside the `listenables` callback to
  /// resolve and watch them.
  ///
  /// You can also access nested listenables owned by a provided object
  /// and use `.watch` directly on them. For example,
  /// `of<AuthNotifier>().signInMutation.watch` watches a mutation owned
  /// by `AuthNotifier`. There is no need to use `.select` here.
  ///
  /// Both provider dependencies and nested listenable dependencies are tracked.
  /// When a provider supplies a different notifier, the `listenables` callback
  /// is re-evaluated to resolve its listenables again. Changes to any watched
  /// listenable also cause the combined state to be re-evaluated.
  /// {@endtemplate}
  ///
  /// {@template provider_kit.state_listener.multi}
  ///
  /// **Listening to multiple Provider-managed notifiers**
  ///
  /// Use `of<P>().watch` to resolve and observe multiple Provider-managed
  /// notifiers.
  ///
  /// ```dart
  /// StateListener.multi(
  ///   listenables: () => (
  ///     user: of<UserNotifier>().watch,
  ///     auth: of<AuthNotifier>().watch,
  ///   ),
  ///   listener: (context, state) {
  ///     // state.user
  ///     // state.auth
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  ///
  /// **Listening to nested listenables**
  ///
  /// You can also access listenables owned by a provided object, such as
  /// mutations and state fields, through `.watch`.
  ///
  /// ```dart
  /// StateListener.multi(
  ///   listenables: () {
  ///     final auth = of<AuthNotifier>();
  ///
  ///     return (
  ///       save: auth.saveMutation.watch,
  ///       user: auth.userField.watch,
  ///     );
  ///   },
  ///   listener: (context, state) {
  ///     // state.save
  ///     // state.user
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateListener.multi({
    Key? key,
    required core.MultiStateListenables<T> listenables,
    required core.ListenerCallback<T> listener,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _MultiStateListener<T>;

  /// {@template provider_kit.state_widget.of}
  /// Resolves a [core.StateListenable] from the current [BuildContext] by its type.
  ///
  /// Use this when a listenable has already been exposed in the widget tree,
  /// for example through a provider from the `provider` package.
  ///
  /// The provided object itself must implement [core.StateListenable].
  /// {@endtemplate}
  /// To listen to a nested listenable exposed by a provider, use
  /// [StateListener.select] instead.
  ///
  /// ```dart
  /// StateListener.of<MyStateListenable, MyState>(
  ///   listener: (context, state) {
  ///     // React to state changes.
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  static StateListener<T> of<P extends core.StateListenable<T>, T>({
    Key? key,
    required core.ListenerCallback<T> listener,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit = false,
    Widget? child,
  }) {
    return _StateListenerOf<P, T>(
      key: key,
      listener: listener,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      child: child,
    );
  }

  /// {@template provider_kit.state_widget.select}
  /// Resolves a Provider-managed object and selects a nested
  /// [core.StateListenable].
  ///
  /// Use this when the provided object exposes a [core.StateListenable], such
  /// as a `Mutation` or `StateField`.
  ///
  /// The selector receives the provided object and returns the listenable
  /// to observe. It may be evaluated multiple times, so return an existing
  /// listenable rather than creating a new instance.
  ///
  /// When the provided object notifies its dependents, the selector is
  /// reevaluated. If the selected listenable has been replaced, the listener
  /// automatically switches to the new instance.
  /// {@endtemplate}
  ///
  /// ```dart
  /// StateListener.select(
  ///   selector: (MyNotifier notifier) => notifier.saveMutation,
  ///   listener: (context, state) {
  ///     // React to mutation state changes.
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  static StateListener<T> select<P extends ChangeNotifier, T>({
    Key? key,
    required SelectStateListenable<P, T> selector,
    required core.ListenerCallback<T> listener,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit = false,
    Widget? child,
  }) {
    return _StateListenerSelect<P, T>(
      key: key,
      selector: selector,
      listener: listener,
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
        ObjectFlagProperty<core.ListenWhen<T>?>.has('listenWhen', listenWhen),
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
  String get debugWidgetName => 'StateListener<$T>';
}
