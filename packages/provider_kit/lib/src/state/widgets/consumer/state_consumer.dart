// ignore_for_file: invalid_use_of_internal_member

import 'package:change_notifier_kit/change_notifier_kit.dart' as core;
// ignore: implementation_imports
import 'package:change_notifier_kit/src/internals.dart'
    show
        MultiStateEngine,
        StateListenerDelegate,
        StateBuilderDelegate,
        MultiStateListenerDelegate,
        MultiStateBuilderDelegate
        ;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider_kit/src/integration/provider_resolver.dart';
import 'package:provider_kit/src/state/multi_state/provider_multi_state_diagnostics.dart';
import 'package:provider_kit/src/state/type_defs/state_callbacks.dart'
    show SelectStateListenable;

part 'state_consumer_base.dart';
part 'state_consumer_impl.dart';
part 'state_consumer_multi.dart';
part 'state_consumer_of.dart';
part 'state_consumer_select.dart';

/// {@macro change_notifier_kit.state_consumer}
///
/// {@template provider_kit.state_consumer.variants}
///
/// - Use [StateConsumer.of] to resolve a listenable from the widget tree.
/// - Use [StateConsumer.select] to select a nested StateListenable from a provider.
/// - Use [StateConsumer.multi] to combine state from multiple listenables.
///
/// If the listenable is available in the widget tree (e.g., exposed through
/// a provider from the `provider` package), use [StateConsumer.of] to retrieve
/// and listen to it:
///
/// ```dart
/// StateConsumer.of<MyStateListenable, MyState>(
///   listener: (context, state) {
///     // Handle side effects.
///   },
///   builder: (context, state, child) {
///     return MyWidget(state);
///   },
///   child: const MyFooter(),
/// );
/// ```
///
/// When the provided object exposes a nested listenable, use
/// [StateConsumer.select] instead. The selector is reevaluated when the
/// provided object notifies its dependents. If the selected listenable
/// is replaced, the consumer automatically switches to the new instance:
///
/// ```dart
/// StateConsumer.select(
///   selector: (MyNotifier notifier) => notifier.saveMutation,
///   listener: (context, state) {
///     // Handle side effects.
///   },
///   builder: (context, state, child) {
///     return MyWidget(state);
///   },
///   child: const MyPage(),
/// );
/// ```
/// {@endtemplate}
///
/// {@macro change_notifier_kit.state_consumer.multi}
/// {@macro provider_kit.state_widget.multi.resolve_providers}
/// {@macro provider_kit.state_consumer.multi}
abstract class StateConsumer<T> extends StatefulWidget {
  @internal
  const StateConsumer.base({
    super.key,
    this.rebuildWhen,
    this.listenWhen,
    this.callListenerOnInit = false,
    this.child,
  });

  /// {@macro change_notifier_kit.state_builder.rebuild_when}
  final core.RebuildWhen<T>? rebuildWhen;

  /// {@macro change_notifier_kit.state_listener.listen_when}
  final core.ListenWhen<T>? listenWhen;

  /// {@macro change_notifier_kit.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  /// {@macro change_notifier_kit.state_builder.child}
  final Widget? child;

  /// {@macro change_notifier_kit.state_consumer}
  /// {@macro provider_kit.state_consumer.variants}
  /// {@macro change_notifier_kit.state_consumer.multi}
  /// {@macro provider_kit.state_widget.multi.resolve_providers}
  ///
  /// {@macro provider_kit.state_consumer.multi}
  const factory StateConsumer({
    Key? key,
    required core.StateListenable<T> listenable,
    required core.StateWidgetBuilder<T> builder,
    required core.ListenerCallback<T> listener,
    core.RebuildWhen<T>? rebuildWhen,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _StateConsumer<T>;

  /// {@macro change_notifier_kit.state_consumer.multi}
  ///
  /// {@macro provider_kit.state_widget.multi.resolve_providers}
  ///
  /// {@template provider_kit.state_consumer.multi}
  ///
  /// **Listening to multiple Provider-managed notifiers**
  ///
  /// ```dart
  /// StateConsumer.multi(
  ///   listenables: () => (
  ///     user: of<UserNotifier>().watch,
  ///     auth: of<AuthNotifier>().watch,
  ///   ),
  ///   builder: (context, state, child) {
  ///     return Column(
  ///       children: [
  ///         Text(state.user.name),
  ///         Text(state.auth.name),
  ///         if (child != null) child,
  ///       ],
  ///     );
  ///   },
  ///   listener: (context, state) {
  ///     // React to combined state changes.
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
  /// StateConsumer.multi(
  ///   listenables: () {
  ///     final auth = of<AuthNotifier>();
  ///
  ///     return (
  ///       save: auth.saveMutation.watch,
  ///       user: auth.userField.watch,
  ///     );
  ///   },
  ///   builder: (context, state, child) {
  ///     return Column(
  ///       children: [
  ///         if (state.save.isLoading)
  ///           const CircularProgressIndicator(),
  ///         Text(state.user.name),
  ///         if (child != null) child,
  ///       ],
  ///     );
  ///   },
  ///   listener: (context, state) {
  ///     if (state.save.hasError) {
  ///       // Handle the save error.
  ///     }
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateConsumer.multi({
    Key? key,
    required core.MultiStateListenables<T> listenables,
    required core.StateWidgetBuilder<T> builder,
    required core.ListenerCallback<T> listener,
    core.RebuildWhen<T>? rebuildWhen,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _MultiStateConsumer<T>;

  /// {@macro provider_kit.state_widget.of}
  ///
  /// To listen to a nested listenable exposed by a provider, use
  /// [StateConsumer.select] instead.
  ///
  /// ```dart
  /// StateConsumer.of<MyStateListenable, MyState>(
  ///   listener: (context, state) {
  ///     // Handle side effects.
  ///   },
  ///   builder: (context, state, child) {
  ///     return MyWidget(state);
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  static StateConsumer<T> of<P extends core.StateListenable<T>, T>({
    Key? key,
    required core.StateWidgetBuilder<T> builder,
    required core.ListenerCallback<T> listener,
    core.RebuildWhen<T>? rebuildWhen,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit = false,
    Widget? child,
  }) {
    return _StateConsumerOf<P, T>(
      key: key,
      builder: builder,
      listener: listener,
      rebuildWhen: rebuildWhen,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      child: child,
    );
  }

  /// {@macro provider_kit.state_widget.select}
  ///
  /// ```dart
  /// StateConsumer.select(
  ///   selector: (MyNotifier notifier) => notifier.saveMutation,
  ///   listener: (context, state) {
  ///     // Handle side effects.
  ///   },
  ///   builder: (context, state, child) {
  ///     return MyWidget(state);
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  static StateConsumer<T> select<P extends ChangeNotifier, T>({
    Key? key,
    required SelectStateListenable<P, T> selector,
    required core.StateWidgetBuilder<T> builder,
    required core.ListenerCallback<T> listener,
    core.RebuildWhen<T>? rebuildWhen,
    core.ListenWhen<T>? listenWhen,
    bool callListenerOnInit = false,
    Widget? child,
  }) {
    return _StateConsumerSelect<P, T>(
      key: key,
      selector: selector,
      builder: builder,
      listener: listener,
      rebuildWhen: rebuildWhen,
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
        ObjectFlagProperty<core.RebuildWhen<T>?>.has(
          'rebuildWhen',
          rebuildWhen,
        ),
      )
      ..add(
        ObjectFlagProperty<core.ListenWhen<T>?>.has('listenWhen', listenWhen),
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

  /// The public widget name used in diagnostics and assertions.
  String get debugWidgetName => 'StateConsumer<$T>';
}
