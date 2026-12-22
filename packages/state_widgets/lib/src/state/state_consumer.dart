import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/engine/combined_state_engine.dart';
import 'package:state_widgets/src/engine/selected_state_source.dart';
import 'package:state_widgets/src/engine/state_engine.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// {@template state_widgets.state_consumer}
/// Rebuilds its UI and calls a listener when the state of a [StateSource]
/// changes: a `StateBuilder` and a `StateListener` in one widget.
///
/// When the state changes, `listener` is called if [listenWhen] allows the
/// change, and the widget rebuilds if [buildWhen] allows it. The two filters
/// are independent. [child] is passed to `builder` and isn't rebuilt.
///
/// ```dart
/// StateConsumer(
///   source: (context) => cart,
///   listenWhen: (previous, current) => current.length > previous.length,
///   listener: (context, items) => showAddedMessage(context),
///   builder: (context, items, child) => CartBadge(count: items.length),
/// );
/// ```
/// {@endtemplate}
///
/// {@macro state_widgets.state_consumer.select}
///
/// {@macro state_widgets.state_consumer.combine}
abstract class StateConsumer<T> extends StatelessWidget {
  const StateConsumer._({
    super.key,
    required this.builder,
    required this.listener,
    this.buildWhen,
    this.listenWhen,
    this.callListenerOnInit = false,
    this.child,
  });

  /// {@macro state_widgets.state_consumer}
  ///
  /// {@macro state_widgets.state_consumer.select}
  ///
  /// {@macro state_widgets.state_consumer.combine}
  const factory StateConsumer({
    Key? key,
    required StateSourceResolver<T> source,
    required StateWidgetBuilder<T> builder,
    required StateWidgetListener<T> listener,
    BuildWhen<T>? buildWhen,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _StateConsumer<T>;

  /// {@template state_widgets.state_consumer.select}
  /// ### Consuming part of a state
  ///
  /// Use [StateConsumer.select] when the UI and the listener depend on part
  /// of a source's state. `selector` returns that part, and the widget
  /// rebuilds and calls the listener only when it changes. `builder`,
  /// `listener`, [buildWhen], and [listenWhen] receive the selected value:
  ///
  /// ```dart
  /// StateConsumer.select(
  ///   source: (context) => cart,
  ///   selector: (items) => items.length,
  ///   listener: (context, count) => showAddedMessage(context),
  ///   builder: (context, count, child) => CartBadge(count: count),
  /// );
  /// ```
  /// {@endtemplate}
  static StateConsumer<T> select<S, T>({
    Key? key,
    required StateSourceResolver<S> source,
    required StateSelector<S, T> selector,
    required StateWidgetBuilder<T> builder,
    required StateWidgetListener<T> listener,
    BuildWhen<T>? buildWhen,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit = false,
    Widget? child,
  }) {
    return _SelectStateConsumer<S, T>(
      key: key,
      source: source,
      selector: selector,
      builder: builder,
      listener: listener,
      buildWhen: buildWhen,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      child: child,
    );
  }

  /// {@template state_widgets.state_consumer.combine}
  /// ### Consuming several sources
  ///
  /// Use [StateConsumer.combine] when the UI and the listener depend on several
  /// sources. The `source` callback reads each one through `.watch` and
  /// returns one combined state. Every source read this way is tracked, and
  /// the callback runs again whenever one of them changes.
  ///
  /// The combined state is passed to `builder`, `listener`, [buildWhen], and
  /// [listenWhen]. It can be any type, such as a record, a list, or your own
  /// class:
  ///
  /// ```dart
  /// StateConsumer.combine(
  ///   source: (context) => (user: session.watch, save: saveProfile.watch),
  ///   listener: (context, state) {
  ///     if (state.save.isError) showErrorMessage(context);
  ///   },
  ///   builder: (context, state, child) => ProfileForm(
  ///     user: state.user,
  ///     isSaving: state.save.isLoading,
  ///   ),
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateConsumer.combine({
    Key? key,
    required CombinedStateSource<T> source,
    required StateWidgetBuilder<T> builder,
    required StateWidgetListener<T> listener,
    BuildWhen<T>? buildWhen,
    ListenWhen<T>? listenWhen,
    bool callListenerOnInit,
    Widget? child,
  }) = _CombinedStateConsumer<T>;

  /// {@macro state_widgets.state_builder.builder}
  final StateWidgetBuilder<T> builder;

  /// {@macro state_widgets.state_listener.listener}
  final StateWidgetListener<T> listener;

  /// {@macro state_widgets.state_builder.build_when}
  final BuildWhen<T>? buildWhen;

  /// {@macro state_widgets.state_listener.listen_when}
  final ListenWhen<T>? listenWhen;

  /// {@macro state_widgets.state_listener.call_listener_on_init}
  final bool callListenerOnInit;

  /// {@macro state_widgets.state_builder.child}
  final Widget? child;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<StateWidgetBuilder<T>>.has('builder', builder))
      ..add(
        ObjectFlagProperty<StateWidgetListener<T>>.has('listener', listener),
      )
      ..add(ObjectFlagProperty<BuildWhen<T>?>.has('buildWhen', buildWhen))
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
}

final class _StateConsumer<T> extends StateConsumer<T> {
  const _StateConsumer({
    super.key,
    required this.source,
    required super.builder,
    required super.listener,
    super.buildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final StateSourceResolver<T> source;

  @override
  Widget build(BuildContext context) {
    return StateEngine<T>(
      source: source(context),
      builder: builder,
      listener: listener,
      buildWhen: buildWhen,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'StateConsumer<$T>',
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

final class _SelectStateConsumer<S, T> extends StateConsumer<T> {
  const _SelectStateConsumer({
    super.key,
    required this.source,
    required this.selector,
    required super.builder,
    required super.listener,
    super.buildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final StateSourceResolver<S> source;

  final StateSelector<S, T> selector;

  @override
  Widget build(BuildContext context) {
    return StateEngine<T>(
      source: SelectedStateSource<S, T>(source(context), selector),
      builder: builder,
      listener: listener,
      buildWhen: buildWhen,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'StateConsumer<$T>.select',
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

final class _CombinedStateConsumer<T> extends StateConsumer<T> {
  const _CombinedStateConsumer({
    super.key,
    required this.source,
    required super.builder,
    required super.listener,
    super.buildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super._();

  final CombinedStateSource<T> source;

  @override
  Widget build(BuildContext context) {
    return CombinedStateEngine<T>(
      source: source,
      builder: builder,
      listener: listener,
      buildWhen: buildWhen,
      listenWhen: listenWhen,
      callListenerOnInit: callListenerOnInit,
      widgetName: 'StateConsumer<$T>.combine',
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
