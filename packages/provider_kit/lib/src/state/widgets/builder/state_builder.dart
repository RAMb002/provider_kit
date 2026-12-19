// ignore_for_file: invalid_use_of_internal_member

import 'package:change_notifier_kit/change_notifier_kit.dart' as core;
// ignore: implementation_imports
import 'package:change_notifier_kit/src/internals.dart'
    show
        MultiStateEngine,
           StateBuilderDelegate,
        MultiStateBuilderDelegate;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider_kit/src/integration/provider_resolver.dart';
import 'package:provider_kit/src/state/multi_state/provider_multi_state_diagnostics.dart';
import 'package:provider_kit/src/state/type_defs/state_callbacks.dart'
    show SelectStateListenable;

part 'state_builder_multi.dart';
part 'state_builder_base.dart';
part 'state_builder_impl.dart';
part 'state_builder_of.dart';
part 'state_builder_select.dart';

/// {@macro change_notifier_kit.state_builder}
///
/// {@template provider_kit.state_builder.variants}
///
/// - Use [StateBuilder.of] to resolve a listenable from the widget tree.
/// - Use [StateBuilder.select] to select a nested StateListenable from a provider.
/// - Use [StateBuilder.multi] to combine state from multiple listenables.
///
/// If the listenable is available in the widget tree (e.g., exposed through
/// a provider from the `provider` package), use [StateBuilder.of] to retrieve
/// and build from it:
///
/// ```dart
/// StateBuilder.of<MyStateListenable, MyState>(
///   builder: (context, state, child) {
///     return MyWidget(state);
///   },
///   child: const MyFooter(),
/// );
/// ```
///
/// When the provided object exposes a nested listenable, use
/// [StateBuilder.select] instead. The selector is reevaluated when the
/// provided object notifies its dependents. If the selected listenable
/// is replaced, the builder automatically switches to the new instance:
///
/// ```dart
/// StateBuilder.select(
///   selector: (MyNotifier notifier) => notifier.saveMutation,
///   builder: (context, state, child) {
///     return MyWidget(state);
///   },
///   child: const MyPage(),
/// );
/// ```
/// {@endtemplate}
///
/// {@macro change_notifier_kit.state_builder.multi}
/// {@macro provider_kit.state_widget.multi.resolve_providers}
///
/// {@macro provider_kit.state_builder.multi}
abstract class StateBuilder<T> extends StatefulWidget {
  @internal
  const StateBuilder.base({super.key, this.rebuildWhen, this.child});

  /// {@macro change_notifier_kit.state_builder.rebuild_when}
  final core.RebuildWhen<T>? rebuildWhen;

  /// {@macro change_notifier_kit.state_builder.child}
  final Widget? child;

  /// {@macro change_notifier_kit.state_builder}
  /// {@macro provider_kit.state_builder.variants}
  /// {@macro change_notifier_kit.state_builder.multi}
  /// {@macro provider_kit.state_widget.multi.resolve_providers}
  ///
  /// {@macro provider_kit.state_builder.multi}
  const factory StateBuilder({
    Key? key,
    required core.StateListenable<T> listenable,
    required core.StateWidgetBuilder<T> builder,
    core.RebuildWhen<T>? rebuildWhen,
    Widget? child,
  }) = _StateBuilder<T>;

  /// {@macro change_notifier_kit.state_builder.multi}
  ///
  /// {@macro provider_kit.state_widget.multi.resolve_providers}
  ///
  /// {@template provider_kit.state_builder.multi}
  ///
  /// **Listening to multiple Provider-managed notifiers**
  ///
  /// ```dart
  /// StateBuilder.multi(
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
  /// StateBuilder.multi(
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
  ///   child: const MyPage(),
  /// );
  /// ```
  /// {@endtemplate}
  const factory StateBuilder.multi({
    Key? key,
    required core.MultiStateListenables<T> listenables,
    required core.StateWidgetBuilder<T> builder,
    core.RebuildWhen<T>? rebuildWhen,
    Widget? child,
  }) = _MultiStateBuilder<T>;

  /// {@macro provider_kit.state_widget.of}
  ///
  /// To build from a nested listenable exposed by a provider, use
  /// [StateBuilder.select] instead.
  ///
  /// ```dart
  /// StateBuilder.of<MyStateListenable, MyState>(
  ///   builder: (context, state, child) {
  ///     return MyWidget(state);
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  static StateBuilder<T> of<P extends core.StateListenable<T>, T>({
    Key? key,
    required core.StateWidgetBuilder<T> builder,
    core.RebuildWhen<T>? rebuildWhen,
    Widget? child,
  }) {
    return _StateBuilderOf<P, T>(
      key: key,
      builder: builder,
      rebuildWhen: rebuildWhen,
      child: child,
    );
  }

  /// {@macro provider_kit.state_widget.select}
  ///
  /// ```dart
  /// StateBuilder.select(
  ///   selector: (MyNotifier notifier) => notifier.saveMutation,
  ///   builder: (context, state, child) {
  ///     return MyWidget(state);
  ///   },
  ///   child: const MyPage(),
  /// );
  /// ```
  static StateBuilder<T> select<P extends ChangeNotifier, T>({
    Key? key,
    required SelectStateListenable<P, T> selector,
    required core.StateWidgetBuilder<T> builder,
    core.RebuildWhen<T>? rebuildWhen,
    Widget? child,
  }) {
    return _StateBuilderSelect<P, T>(
      key: key,
      selector: selector,
      builder: builder,
      rebuildWhen: rebuildWhen,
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
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }

  /// The public widget name used in diagnostics and assertions.
  String get debugWidgetName => 'StateBuilder<$T>';
}
