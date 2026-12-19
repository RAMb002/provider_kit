// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'package:change_notifier_kit/change_notifier_kit.dart' as core;
import 'package:change_notifier_kit/change_notifier_kit_base.dart' show MultiViewStateAggregateSnapshot;
import 'package:change_notifier_kit/src/internals.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider_kit/src/integration/provider_resolver.dart';
import 'package:provider_kit/src/state/multi_state/provider_multi_state_diagnostics.dart';
import 'package:provider_kit/src/view_state/widgets/view_state_widget_delegate.dart';

part 'view_state_builder_base.dart';
part 'view_state_builder_impl.dart';
part 'view_state_builder_multi.dart';
part 'view_state_builder_of.dart';

/// {@macro change_notifier_kit.view_state_builder}
///
/// {@template provider_kit.view_state_builder.of}
///
/// If the view-state listenable is available in the widget tree (e.g.,
/// exposed through `Provider`), you can use [ViewStateBuilder.of] to
/// retrieve it:
///
/// ```dart
/// ViewStateBuilder.of<MyViewStateListenable, MyData>(
///   dataBuilder: (context, data, child) {
///     return MyDataWidget(data: data);
///   },
///   loadingBuilder: (context, details) {
///     return MyLoadingWidget(message: details.message);
///   },
/// );
/// ```
///
/// {@endtemplate}
///
/// {@macro change_notifier_kit.view_state_builder.multi.short}
///
/// {@template provider_kit.view_state_builder.multi.provider.short}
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
/// ViewStateBuilder.multi(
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
///   child: const MyPage(),
/// );
/// ```
///
/// {@endtemplate}
///
/// {@macro change_notifier_kit.view_state_builder.message_localization}
abstract class ViewStateBuilder<T> extends StatefulWidget {
  @internal
  const ViewStateBuilder.base({
    super.key,
    required this.dataBuilder,
    this.initialBuilder,
    this.errorBuilder,
    this.loadingBuilder,
    this.emptyBuilder,
    this.isSliver = false,
    this.child,
  });

  /// {@macro change_notifier_kit.view_state.initial_builder}
  final core.InitialStateBuilder? initialBuilder;

  /// {@macro change_notifier_kit.view_state.data_builder}
  final core.DataStateBuilder<T> dataBuilder;

  /// {@macro change_notifier_kit.view_state.error_builder}
  final core.ErrorStateBuilder? errorBuilder;

  /// {@macro change_notifier_kit.view_state.loading_builder}
  final core.LoadingStateBuilder? loadingBuilder;

  /// {@macro change_notifier_kit.view_state.empty_builder}
  final core.EmptyStateBuilder? emptyBuilder;

  /// {@macro change_notifier_kit.view_state.is_sliver}
  final bool isSliver;

  /// {@macro change_notifier_kit.view_state_builder.child}
  final Widget? child;

  /// {@macro change_notifier_kit.view_state_builder}
  /// {@macro provider_kit.view_state_builder.of}
  /// {@macro change_notifier_kit.view_state_builder.multi.short}
  /// {@macro provider_kit.view_state_builder.multi.provider.short}
  /// {@macro change_notifier_kit.view_state_builder.message_localization}
  const factory ViewStateBuilder({
    Key? key,
    required core.ViewStateListenable<T> listenable,
    required core.DataStateBuilder<T> dataBuilder,
    core.InitialStateBuilder? initialBuilder,
    core.ErrorStateBuilder? errorBuilder,
    core.LoadingStateBuilder? loadingBuilder,
    core.EmptyStateBuilder? emptyBuilder,
    core.RebuildWhen<core.ViewState<T>>? rebuildWhen,
    bool isSliver,
    Widget? child,
  }) = _ViewStateBuilder<T>;

  /// {@macro change_notifier_kit.multi_view_state_builder.description}
  ///
  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@macro change_notifier_kit.multi_view_state.aggregation}
  ///
  /// {@macro change_notifier_kit.multi_view_state_builder.details}
  ///
  /// {@macro provider_kit.view_state_builder.multi.provider.short}
  const factory ViewStateBuilder.multi({
    Key? key,
    required core.MultiStateListenables<T> listenables,
    required core.DataStateBuilder<T> dataBuilder,
    core.InitialStateBuilder? initialBuilder,
    core.ErrorStateBuilder? errorBuilder,
    core.LoadingStateBuilder? loadingBuilder,
    core.EmptyStateBuilder? emptyBuilder,
    core.RebuildWhen<T>? rebuildWhen,
    bool isSliver,
    Widget? child,
  }) = _MultiViewStateBuilder<T>;

  /// {@macro provider_kit.view_state_builder.of}
  static ViewStateBuilder<T> of<P extends core.ViewStateListenable<T>, T>({
    Key? key,
    required core.DataStateBuilder<T> dataBuilder,
    core.InitialStateBuilder? initialBuilder,
    core.ErrorStateBuilder? errorBuilder,
    core.LoadingStateBuilder? loadingBuilder,
    core.EmptyStateBuilder? emptyBuilder,
    core.RebuildWhen<core.ViewState<T>>? rebuildWhen,
    bool isSliver = false,
    Widget? child,
  }) {
    return _ViewStateBuilderOf<P, T>(
      key: key,
      dataBuilder: dataBuilder,
      initialBuilder: initialBuilder,
      errorBuilder: errorBuilder,
      loadingBuilder: loadingBuilder,
      emptyBuilder: emptyBuilder,
      rebuildWhen: rebuildWhen,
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
        DiagnosticsProperty<bool>('isSliver', isSliver, defaultValue: false),
      )
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }

  /// The public widget name used in diagnostics.
  String get debugWidgetName => 'ViewStateBuilder<$T>';
}
