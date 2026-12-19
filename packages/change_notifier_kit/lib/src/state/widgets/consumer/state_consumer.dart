import 'package:change_notifier_kit/src/base/state_listenable.dart';
import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart'
    show MultiStateEngine;
import 'package:change_notifier_kit/src/state/type_defs/state_callbacks.dart';
import 'package:change_notifier_kit/src/state/widgets/state_engine.dart';
import 'package:change_notifier_kit/src/state/widgets/state_widget_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'multi_state_consumer.dart';
part 'state_consumer_base.dart';
part 'state_consumer_impl.dart';

/// {@template change_notifier_kit.state_consumer}
/// A widget that both listens to state changes and rebuilds its UI.
///
/// The `listener` callback is called when the state changes and [listenWhen]
/// allows the change. The builder is called when the state changes and
/// [rebuildWhen] allows the rebuild.
///
/// The optional [callListenerOnInit] can be used to invoke the listener once
/// after initialization. The [child] is preserved across rebuilds.
///
/// ### Example
///
/// ```dart
/// StateConsumer(
///   listenable: myStateListenable,
///   callListenerOnInit: false, // Default is false
///   listenWhen: (previous, current) {
///     // Return true/false to control listener invocation based on state changes
///   },
///   listener: (context, state) {
///     // Perform side effects in response to state changes.
///   },
///   rebuildWhen: (previous, current) {
///     // Return true/false to control when the widget should rebuild
///   },
///   builder: (context, state, child) {
///     // Build your widget tree based on the state
///     return MyWidget(state);
///   },
///   child: SomeStaticWidget(), // Preserved across rebuilds
/// );
/// ```
/// {@endtemplate}
///
/// {@macro change_notifier_kit.state_consumer.multi}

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
  final RebuildWhen<T>? rebuildWhen;

  /// {@macro change_notifier_kit.state_listener.listen_when}
  final ListenWhen<T>? listenWhen;

  /// {@macro change_notifier_kit.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  /// {@macro change_notifier_kit.state_builder.child}
  final Widget? child;

  /// {@macro change_notifier_kit.state_consumer}
  const factory StateConsumer({
    Key? key,
    required StateListenable<T> listenable,
    required StateWidgetBuilder<T> builder,
    required ListenerCallback<T> listener,
    RebuildWhen<T>? rebuildWhen,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _StateConsumer<T>;

  /// {@template change_notifier_kit.state_consumer.multi}
  /// ### Listening to Multiple Listenables
  ///
  /// Use [StateConsumer.multi] when the builder and listener depend on
  /// multiple listenables. The [listenables] callback builds a single
  /// combined state by reading listenables through `.watch`. Every watched listenable is
  /// tracked automatically, and the combined state is re-evaluated whenever any
  /// of those listenables change.
  ///
  /// The combined state returned by [listenables] is passed to [builder],
  /// [listener], [rebuildWhen], and [listenWhen]. It can be any Dart type,
  /// including a record, list, or custom object.
  ///
  /// A record can be used when you want named values:
  ///
  /// ```dart
  /// StateConsumer.multi(
  ///   listenables: () => (
  ///     user: userNotifier.watch,
  ///     loading: loadingField.watch,
  ///     save: saveMutation.watch,
  ///   ),
  ///   builder: (context, state, child) {
  ///     return Column(
  ///       children: [
  ///         Text(state.user.name),
  ///         if (state.loading)
  ///           const CircularProgressIndicator(),
  ///         if (state.save.isLoading)
  ///           const Text('Saving...'),
  ///         child!,
  ///       ],
  ///     );
  ///   },
  ///   listener: (context, state) {
  ///     if (state.save.hasError) {
  ///       // Handle save error
  ///     }
  ///   },
  ///   child: const MyFooter(),
  /// );
  /// ```
  ///
  /// A list can be used when working with multiple listenables of the same type:
  ///
  /// ```dart
  /// StateConsumer.multi(
  ///   listenables: () => mutations
  ///       .map((mutation) => mutation.watch)
  ///       .toList(),
  ///   builder: (context, state, child) {
  ///     final isLoading = state.any((value) => value.isLoading);
  ///
  ///     return isLoading
  ///         ? const CircularProgressIndicator()
  ///         : const YourWidget();
  ///   },
  ///   listener: (context, state) {
  ///     if (state.any((value) => value.hasError)) {
  ///       // Handle error
  ///     }
  ///   },
  /// );
  /// ```
  ///
  /// A custom object can be used when you want a named combined state type:
  ///
  /// ```dart
  /// StateConsumer.multi(
  ///   listenables: () => CombinedState(
  ///     user: userNotifier.watch,
  ///     loading: loadingField.watch,
  ///   ),
  ///   builder: (context, state, child) {
  ///     return Text(state.user.name);
  ///   },
  ///   listener: (context, state) {
  ///     if (state.loading) {
  ///       // Handle loading
  ///     }
  ///   },
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateConsumer.multi({
    Key? key,
    required MultiStateListenables<T> listenables,
    required StateWidgetBuilder<T> builder,
    required ListenerCallback<T> listener,
    RebuildWhen<T>? rebuildWhen,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _MultiStateConsumer<T>;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<RebuildWhen<T>?>.has('rebuildWhen', rebuildWhen))
      ..add(ObjectFlagProperty<ListenWhen<T>?>.has('listenWhen', listenWhen))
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
