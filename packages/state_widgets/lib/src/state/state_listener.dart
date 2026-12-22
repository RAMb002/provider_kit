import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:nested/nested.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/engine/combined_state_engine.dart';
import 'package:state_widgets/src/engine/selected_state_source.dart';
import 'package:state_widgets/src/engine/state_engine.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// {@template state_widgets.state_listener}
/// Calls a listener when the state of a [StateSource] changes, for side
/// effects such as navigating, or showing a snack bar or a dialog.
///
/// When the state changes, `listener` is called if [listenWhen] allows the
/// change. The [child] is shown as is and never rebuilt by this widget. Set
/// [callListenerOnInit] to also call the listener once with the initial
/// state.
///
/// ```dart
/// StateListener(
///   source: (context) => session,
///   listenWhen: (previous, current) => previous != current, // The default.
///   listener: (context, user) {
///     if (user == null) {
///       Navigator.of(context).popUntil((route) => route.isFirst);
///     }
///   },
///   child: const AccountPage(),
/// );
/// ```
/// {@endtemplate}
///
/// {@macro state_widgets.state_listener.select}
///
/// {@macro state_widgets.state_listener.combine}
abstract class StateListener<T> extends SingleChildStatelessWidget {
  const StateListener._({
    super.key,
    required this.listener,
    this.listenWhen,
    this.callListenerOnInit = false,
    super.child,
  });

  /// {@macro state_widgets.state_listener}
  ///
  /// {@macro state_widgets.state_listener.select}
  ///
  /// {@macro state_widgets.state_listener.combine}
  const factory StateListener({
    Key? key,
    required StateSourceResolver<T> source,
    required StateWidgetListener<T> listener,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _StateListener<T>;

  /// {@template state_widgets.state_listener.select}
  /// ### Listening to part of a state
  ///
  /// Use [StateListener.select] when a listener depends on part of a
  /// source's state. `selector` returns that part, and the listener is called
  /// only when it changes. `listener` and [listenWhen] receive the selected
  /// value:
  ///
  /// ```dart
  /// StateListener.select(
  ///   source: (context) => checkout,
  ///   selector: (state) => state.isPaid,
  ///   listener: (context, isPaid) {
  ///     if (isPaid) Navigator.of(context).pushNamed('/receipt');
  ///   },
  ///   child: const CheckoutPage(),
  /// );
  /// ```
  /// {@endtemplate}
  static StateListener<T> select<S, T>({
    Key? key,
    required StateSourceResolver<S> source,
    required StateSelector<S, T> selector,
    required StateWidgetListener<T> listener,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit = false,
    Widget? child,
  }) {
    return _SelectStateListener<S, T>(
      key: key,
      source: source,
      selector: selector,
      listener: listener,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      child: child,
    );
  }

  /// {@template state_widgets.state_listener.combine}
  /// ### Listening to several sources
  ///
  /// Use [StateListener.combine] when a listener depends on several sources.
  /// The `source` callback reads each one through `.watch` and returns one
  /// combined state. Every source read this way is tracked, and the callback
  /// runs again whenever one of them changes.
  ///
  /// The combined state is passed to `listener` and [listenWhen]. It can be
  /// any type, such as a record, a list, or your own class:
  ///
  /// ```dart
  /// StateListener.combine(
  ///   source: (context) => (user: session.watch, save: saveProfile.watch),
  ///   listener: (context, state) {
  ///     if (state.save.isSuccess) showSavedMessage(context, state.user);
  ///   },
  ///   child: const ProfilePage(),
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateListener.combine({
    Key? key,
    required CombinedStateSource<T> source,
    required StateWidgetListener<T> listener,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _CombinedStateListener<T>;

  /// {@template state_widgets.state_listener.listener}
  /// Called with the new state when the state changes and [listenWhen]
  /// allows the change.
  ///
  /// For the `.select` widgets, the state is the selected value. For the
  /// `.combine` widgets, it's the combined state returned by the `source`
  /// callback.
  /// {@endtemplate}
  final StateWidgetListener<T> listener;

  /// {@template state_widgets.state_listener.listen_when}
  /// Decides whether the listener is called when the state changes.
  ///
  /// Receives the previous and current state. For the `.select` widgets,
  /// these are the selected values. For the `.combine` widgets, they're the
  /// combined states returned by the `source` callback.
  ///
  /// Without it, the listener is called when the states aren't equal.
  /// {@endtemplate}
  final ListenWhen<T>? listenWhen;

  /// {@template state_widgets.state_listener.call_listener_on_init}
  /// Whether the listener is also called once with the initial state, after
  /// the first frame.
  ///
  /// Changes that arrive before that call are delivered after it, in order.
  /// Defaults to `false`.
  /// {@endtemplate}
  final bool callListenerOnInit;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<StateWidgetListener<T>>.has('listener', listener),
      )
      ..add(ObjectFlagProperty<ListenWhen<T>?>.has('listenWhen', listenWhen))
      ..add(
        DiagnosticsProperty<bool>(
          'callListenerOnInit',
          callListenerOnInit,
          defaultValue: false,
        ),
      );
  }
}

final class _StateListener<T> extends StateListener<T> {
  const _StateListener({
    super.key,
    required this.source,
    required super.listener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final StateSourceResolver<T> source;

  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return StateEngine<T>(
      source: source(context),
      listener: listener,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'StateListener<$T>',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      ObjectFlagProperty<StateSourceResolver<T>>.has('source', source),
    );
  }
}

final class _SelectStateListener<S, T> extends StateListener<T> {
  const _SelectStateListener({
    super.key,
    required this.source,
    required this.selector,
    required super.listener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final StateSourceResolver<S> source;

  final StateSelector<S, T> selector;

  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return StateEngine<T>(
      source: SelectedStateSource<S, T>(source(context), selector),
      listener: listener,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'StateListener<$T>.select',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<StateSourceResolver<S>>.has('source', source))
      ..add(ObjectFlagProperty<StateSelector<S, T>>.has('selector', selector));
  }
}

final class _CombinedStateListener<T> extends StateListener<T> {
  const _CombinedStateListener({
    super.key,
    required this.source,
    required super.listener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final CombinedStateSource<T> source;

  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return CombinedStateEngine<T>(
      source: source,
      listener: listener,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'StateListener<$T>.combine',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      ObjectFlagProperty<CombinedStateSource<T>>.has('source', source),
    );
  }
}
