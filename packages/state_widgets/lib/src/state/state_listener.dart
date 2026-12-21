import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:nested/nested.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/engine/multi_state_engine.dart';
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
///   source: session,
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
/// {@macro state_widgets.state_listener.multi}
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
  /// {@macro state_widgets.state_listener.multi}
  const factory StateListener({
    Key? key,
    required StateSource<T> source,
    required StateWidgetListener<T> listener,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _StateListener<T>;

  /// {@template state_widgets.state_listener.multi}
  /// ### Listening to several sources
  ///
  /// Use [StateListener.multi] when a listener depends on several sources.
  /// The `source` callback reads each one through `.watch` and returns one
  /// combined state. Every source read this way is tracked, and the callback
  /// runs again whenever one of them changes.
  ///
  /// The combined state is passed to `listener` and [listenWhen]. It can be
  /// any type, such as a record, a list, or your own class:
  ///
  /// ```dart
  /// StateListener.multi(
  ///   source: () => (user: session.watch, save: saveProfile.watch),
  ///   listener: (context, state) {
  ///     if (state.save.isSuccess) showSavedMessage(context, state.user);
  ///   },
  ///   child: const ProfilePage(),
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateListener.multi({
    Key? key,
    required MultiStateSource<T> source,
    required StateWidgetListener<T> listener,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _MultiStateListener<T>;

  /// {@template state_widgets.state_listener.listener}
  /// Called with the new state when the state changes and [listenWhen]
  /// allows the change.
  ///
  /// For the `.multi` widgets, the state is the combined state returned by
  /// the `source` callback.
  /// {@endtemplate}
  final StateWidgetListener<T> listener;

  /// {@template state_widgets.state_listener.listen_when}
  /// Decides whether the listener is called when the state changes.
  ///
  /// Receives the previous and current state. For the `.multi` widgets, these
  /// are the combined states returned by the `source` callback.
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

  final StateSource<T> source;

  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return StateEngine<T>(
      source: source,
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
    properties.add(DiagnosticsProperty<StateSource<T>>('source', source));
  }
}

final class _MultiStateListener<T> extends StateListener<T> {
  const _MultiStateListener({
    super.key,
    required this.source,
    required super.listener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final MultiStateSource<T> source;

  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return MultiStateEngine<T>(
      source: source,
      listener: listener,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'StateListener<$T>.multi',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      ObjectFlagProperty<MultiStateSource<T>>.has('source', source),
    );
  }
}
