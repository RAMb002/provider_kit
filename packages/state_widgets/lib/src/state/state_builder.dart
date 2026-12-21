import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/engine/multi_state_engine.dart';
import 'package:state_widgets/src/engine/selected_state_source.dart';
import 'package:state_widgets/src/engine/state_engine.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// {@template state_widgets.state_builder}
/// Rebuilds its UI when the state of a [StateSource] changes.
///
/// [builder] builds the UI from the current state. When the state changes,
/// the widget rebuilds if [buildWhen] allows the change. [child] is passed to
/// [builder] and isn't rebuilt, so use it for a subtree that doesn't depend
/// on the state.
///
/// ```dart
/// StateBuilder(
///   source: counter,
///   buildWhen: (previous, current) => previous != current, // The default.
///   builder: (context, count, child) => Text('Count: $count'),
/// );
/// ```
/// {@endtemplate}
///
/// {@macro state_widgets.state_builder.select}
///
/// {@macro state_widgets.state_builder.multi}
abstract class StateBuilder<T> extends StatelessWidget {
  const StateBuilder._({
    super.key,
    required this.builder,
    this.buildWhen,
    this.child,
  });

  /// {@macro state_widgets.state_builder}
  ///
  /// {@macro state_widgets.state_builder.select}
  ///
  /// {@macro state_widgets.state_builder.multi}
  const factory StateBuilder({
    Key? key,
    required StateSource<T> source,
    required StateWidgetBuilder<T> builder,
    BuildWhen<T>? buildWhen,
    Widget? child,
  }) = _StateBuilder<T>;

  /// {@template state_widgets.state_builder.select}
  /// ### Building from part of a state
  ///
  /// Use [StateBuilder.select] when the UI depends on part of a source's
  /// state. `selector` returns that part, and the widget rebuilds only when
  /// it changes. [builder] and [buildWhen] receive the selected value:
  ///
  /// ```dart
  /// StateBuilder.select(
  ///   source: products,
  ///   selector: (state) => state.filters,
  ///   builder: (context, filters, child) => FilterBar(filters: filters),
  /// );
  /// ```
  /// {@endtemplate}
  static StateBuilder<T> select<S, T>({
    Key? key,
    required StateSource<S> source,
    required StateSelector<S, T> selector,
    required StateWidgetBuilder<T> builder,
    BuildWhen<T>? buildWhen,
    Widget? child,
  }) {
    return _SelectStateBuilder<S, T>(
      key: key,
      source: source,
      selector: selector,
      builder: builder,
      buildWhen: buildWhen,
      child: child,
    );
  }

  /// {@template state_widgets.state_builder.multi}
  /// ### Building from several sources
  ///
  /// Use [StateBuilder.multi] when the UI depends on several sources. The
  /// `source` callback reads each one through `.watch` and returns one
  /// combined state. Every source read this way is tracked, and the callback
  /// runs again whenever one of them changes.
  ///
  /// The combined state is passed to [builder] and [buildWhen]. It can be any
  /// type. A record gives each state a name:
  ///
  /// ```dart
  /// StateBuilder.multi(
  ///   source: () => (user: session.watch, isSaving: saving.watch),
  ///   builder: (context, state, child) => Column(
  ///     children: [
  ///       Text(state.user.name),
  ///       if (state.isSaving) const SavingIndicator(),
  ///       child!,
  ///     ],
  ///   ),
  ///   child: const Footer(),
  /// );
  /// ```
  ///
  /// A list suits several sources of the same type:
  ///
  /// ```dart
  /// StateBuilder.multi(
  ///   source: () => [for (final Mutation<void> save in saves) save.watch],
  ///   builder: (context, states, child) =>
  ///       states.any((state) => state.isLoading)
  ///           ? const SavingIndicator()
  ///           : const SaveButton(),
  /// );
  /// ```
  ///
  /// Your own class names the combined state:
  ///
  /// ```dart
  /// StateBuilder.multi(
  ///   source: () => Checkout(user: session.watch, cart: cart.watch),
  ///   builder: (context, checkout, child) => CheckoutView(checkout),
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateBuilder.multi({
    Key? key,
    required MultiStateSource<T> source,
    required StateWidgetBuilder<T> builder,
    BuildWhen<T>? buildWhen,
    Widget? child,
  }) = _MultiStateBuilder<T>;

  /// {@template state_widgets.state_builder.builder}
  /// Builds the UI from the current state.
  ///
  /// For [StateBuilder.select], the state is the selected value. For
  /// [StateBuilder.multi], it's the combined state returned by the `source`
  /// callback.
  /// {@endtemplate}
  final StateWidgetBuilder<T> builder;

  /// {@template state_widgets.state_builder.build_when}
  /// Decides whether the widget rebuilds when the state changes.
  ///
  /// Receives the previous and current state. For the `.select` widgets,
  /// these are the selected values. For the `.multi` widgets, they're the
  /// combined states returned by the `source` callback.
  ///
  /// Without it, the widget rebuilds when the states aren't equal.
  /// {@endtemplate}
  final BuildWhen<T>? buildWhen;

  /// {@template state_widgets.state_builder.child}
  /// A widget passed to the builder, which isn't rebuilt when the state
  /// changes.
  /// {@endtemplate}
  final Widget? child;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<StateWidgetBuilder<T>>.has('builder', builder))
      ..add(ObjectFlagProperty<BuildWhen<T>?>.has('buildWhen', buildWhen))
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }
}

final class _StateBuilder<T> extends StateBuilder<T> {
  const _StateBuilder({
    super.key,
    required this.source,
    required super.builder,
    super.buildWhen,
    super.child,
  }) : super._();

  final StateSource<T> source;

  @override
  Widget build(BuildContext context) {
    return StateEngine<T>(
      source: source,
      buildWhen: buildWhen,
      builder: builder,
      widgetName: 'StateBuilder<$T>',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<StateSource<T>>('source', source));
  }
}

final class _SelectStateBuilder<S, T> extends StateBuilder<T> {
  const _SelectStateBuilder({
    super.key,
    required this.source,
    required this.selector,
    required super.builder,
    super.buildWhen,
    super.child,
  }) : super._();

  final StateSource<S> source;

  final StateSelector<S, T> selector;

  @override
  Widget build(BuildContext context) {
    return StateEngine<T>(
      source: SelectedStateSource<S, T>(source, selector),
      buildWhen: buildWhen,
      builder: builder,
      widgetName: 'StateBuilder<$T>.select',
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<StateSource<S>>('source', source))
      ..add(ObjectFlagProperty<StateSelector<S, T>>.has('selector', selector));
  }
}

final class _MultiStateBuilder<T> extends StateBuilder<T> {
  const _MultiStateBuilder({
    super.key,
    required this.source,
    required super.builder,
    super.buildWhen,
    super.child,
  }) : super._();

  final MultiStateSource<T> source;

  @override
  Widget build(BuildContext context) {
    return MultiStateEngine<T>(
      source: source,
      buildWhen: buildWhen,
      builder: builder,
      widgetName: 'StateBuilder<$T>.multi',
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
