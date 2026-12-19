part of 'view_state_builder.dart';

/// Base class for single-view-state-listenable [ViewStateBuilder]
/// implementations.
///
/// Provides shared configuration and behavior for building UI from
/// [ViewStateListenable] instances.
abstract class ViewStateBuilderBase<T> extends ViewStateBuilder<T>
    implements ViewStateBuilderDelegate<T> {
  const ViewStateBuilderBase({
    super.key,
    required this.listenable,
    this.rebuildWhen,
    required super.dataBuilder,
    super.initialBuilder,
    super.errorBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.isSliver,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.view_state_widget.listenable}
  final ViewStateListenable<T> listenable;

  /// {@template change_notifier_kit.view_state_builder.rebuild_when}
  /// Determines whether the widget should rebuild when the view state changes.
  ///
  /// The callback receives the previous and current view states.
  ///
  /// When omitted, the state's `!=` comparison determines whether
  /// the state has changed.
  /// {@endtemplate}
  final RebuildWhen<ViewState<T>>? rebuildWhen;

  @override
  Widget build(BuildContext context, ViewState<T> state, Widget? child) {
    return ViewStateWidgetUtils.buildStateWidget<T>(
      context,
      listenable,
      state,
      initialBuilder,
      dataBuilder,
      errorBuilder,
      loadingBuilder,
      emptyBuilder,
      isSliver,
      child,
    );
  }

  @override
  State<ViewStateBuilderBase<T>> createState() =>
      _ViewStateBuilderBaseState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<ViewStateListenable<T>>('listenable', listenable),
      )
      ..add(
        ObjectFlagProperty<RebuildWhen<ViewState<T>>?>.has(
          'rebuildWhen',
          rebuildWhen,
        ),
      );
  }
}

/// Delegates single-listenable state tracking to [StateEngine].
class _ViewStateBuilderBaseState<T> extends State<ViewStateBuilderBase<T>> {
  @override
  Widget build(BuildContext context) {
    return StateEngine<ViewState<T>>(
      listenable: widget.listenable,
      rebuildWhen: widget.rebuildWhen,
      builder: widget.build,
      widgetName: widget.debugWidgetName,
      child: widget.child,
    );
  }
}
