import 'package:change_notifier_kit/src/base/state_listenable.dart';
import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart'
    show MultiStateEngine;
import 'package:change_notifier_kit/src/state/type_defs/state_callbacks.dart';
import 'package:change_notifier_kit/src/state/widgets/state_engine.dart';
import 'package:change_notifier_kit/src/state/widgets/state_widget_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'multi_state_builder.dart';
part 'state_builder_base.dart';
part 'state_builder_impl.dart';

/// {@template change_notifier_kit.state_builder}
/// A widget that rebuilds its UI when its state changes.
///
/// The builder is called when the state changes and [rebuildWhen] allows the
/// rebuild. The optional [child] is preserved across rebuilds and can be used
/// for a subtree that does not depend on the state.
///
/// ### Example Usage:
/// ```dart
/// StateBuilder(
///   listenable: myStateListenable,
///   rebuildWhen: (previous, current) {
///     // Return true/false to control rebuilding based on state changes
///   },
///   builder: (context, state, child) {
///     // Build your widget tree based on the state
///     return Container();
///   },
///   child: SomeStaticWidget(), // Preserved across rebuilds
/// );
/// ```
/// {@endtemplate}
///
/// {@macro change_notifier_kit.state_builder.multi}

abstract class StateBuilder<T> extends StatefulWidget {
  @internal
  const StateBuilder.base({super.key, this.rebuildWhen, this.child});

  /// {@template change_notifier_kit.state_builder.rebuild_when}
  /// Determines whether the builder should be called when the state changes.
  /// The callback receives the previous and current states.
  ///
  /// For [StateBuilder.multi], the states are the combined values returned
  /// by the `listenables` callback.
  ///
  /// When omitted, ChangeNotifierKit uses the state's `!=` comparison to determine
  /// whether the state has changed.
  /// {@endtemplate}
  final RebuildWhen<T>? rebuildWhen;

  /// {@template change_notifier_kit.state_builder.child}
  /// An optional widget that is passed to `builder` and is not rebuilt when the
  /// state changes.
  /// {@endtemplate}
  final Widget? child;

  /// {@macro change_notifier_kit.state_builder}
  /// {@macro change_notifier_kit.state_builder.multi}
  const factory StateBuilder({
    Key? key,
    required StateListenable<T> listenable,
    required StateWidgetBuilder<T> builder,
    RebuildWhen<T>? rebuildWhen,
    Widget? child,
  }) = _StateBuilder<T>;

  /// {@template change_notifier_kit.state_builder.multi}
  /// ### Listening to Multiple Listenables
  ///
  /// Use [StateBuilder.multi] when a builder depends on the state of multiple
  /// listenables. The [listenables] callback builds a single combined state by
  /// reading listenables state through `.watch`. Every watched listenable is
  /// tracked automatically, and the combined state is re-evaluated whenever any
  /// of those listenables change.
  ///
  /// The combined state returned by [listenables] is passed to [builder] and
  /// [rebuildWhen]. It can be any Dart type, including a record, list, or custom
  /// object.
  ///
  /// A record can be used when you want named values:
  ///
  /// ```dart
  /// StateBuilder.multi(
  ///   listenables: () => (
  ///     user: userNotifier.watch,
  ///     loading: loadingField.watch,
  ///   ),
  ///   builder: (context, state, child) {
  ///     return Column(
  ///       children: [
  ///         Text(state.user.name),
  ///         if (state.loading)
  ///           const CircularProgressIndicator(),
  ///         child!,
  ///       ],
  ///     );
  ///   },
  ///   child: const MyFooter(),
  /// );
  /// ```
  ///
  /// A list can be used when working with multiple listenables of the same type:
  ///
  /// ```dart
  /// StateBuilder.multi(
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
  ///   child: const MyFooter(),
  /// );
  /// ```
  ///
  /// A custom object can be used when you want a named combined state type:
  ///
  /// ```dart
  /// StateBuilder.multi(
  ///   listenables: () => CombinedState(
  ///     user: userNotifier.watch,
  ///     loading: loadingField.watch,
  ///   ),
  ///   builder: (context, state, child) {
  ///     return Text(state.user.name);
  ///   },
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateBuilder.multi({
    Key? key,
    required MultiStateListenables<T> listenables,
    required StateWidgetBuilder<T> builder,
    RebuildWhen<T>? rebuildWhen,
    Widget? child,
  }) = _MultiStateBuilder<T>;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<RebuildWhen<T>?>.has('rebuildWhen', rebuildWhen))
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }

  /// The public widget name used in diagnostics and assertions.
  String get debugWidgetName => 'StateBuilder<$T>';
}
