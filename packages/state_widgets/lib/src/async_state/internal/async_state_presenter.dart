import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/async_state/async_state_details.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';
import 'package:state_widgets/src/async_state/async_state_widget_defaults.dart';
import 'package:state_widgets/src/async_state/internal/async_state_details_resolver.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';

/// Builds the widget for an [AsyncStatePresentation], from the builders of an
/// async widget.
///
/// A state without a builder uses the app's [AsyncStateWidgetDefaults], and
/// then an empty box. Empty data without an empty builder goes to
/// [dataBuilder].
@internal
@immutable
final class AsyncStatePresenter<T> {
  /// Creates a presenter with the builders of an async widget.
  const AsyncStatePresenter({
    required this.dataBuilder,
    required this.initialBuilder,
    required this.loadingBuilder,
    required this.errorBuilder,
    required this.emptyBuilder,
    required this.handleEmpty,
    required this.isSliver,
  });

  /// Builds the widget for data.
  final DataStateBuilder<T> dataBuilder;

  /// Builds the widget for the initial state.
  final InitialStateBuilder? initialBuilder;

  /// Builds the widget for loading.
  final LoadingStateBuilder? loadingBuilder;

  /// Builds the widget for an error.
  final ErrorStateBuilder? errorBuilder;

  /// Builds the widget for empty data.
  final EmptyStateBuilder? emptyBuilder;

  /// Whether empty data shows the empty widget.
  final bool handleEmpty;

  /// Whether the app's defaults and the empty box are built as slivers.
  final bool isSliver;

  /// Builds the widget for [presentation], passing [child] to [dataBuilder].
  Widget build(
    BuildContext context,
    AsyncStatePresentation<T> presentation,
    Widget? child,
  ) {
    return switch (presentation.state) {
      AsyncInitial<T>() => _buildInitial(context),
      final AsyncLoading<T> loading => _buildLoading(
        context,
        resolveLoadingDetails(context, loading),
      ),
      final AsyncError<T> error => _buildError(
        context,
        resolveErrorDetails(context, error, onRetry: presentation.onRetry),
      ),
      AsyncData<T>(:final T data) =>
        _buildEmpty(context, presentation) ?? dataBuilder(context, data, child),
    };
  }

  Widget _buildInitial(BuildContext context) {
    final InitialStateBuilder? builder = initialBuilder;

    if (builder != null) return builder(context);

    return context.initialStateWidget(context, isSliver);
  }

  Widget _buildLoading(BuildContext context, LoadingStateDetails details) {
    final LoadingStateBuilder? builder = loadingBuilder;

    if (builder != null) return builder(context, details);

    return context.loadingStateWidget(context, details, isSliver);
  }

  Widget _buildError(BuildContext context, ErrorStateDetails details) {
    final ErrorStateBuilder? builder = errorBuilder;

    if (builder != null) return builder(context, details);

    return context.errorStateWidget(context, details, isSliver);
  }

  /// The empty widget, or `null` when the data isn't shown as empty.
  Widget? _buildEmpty(
    BuildContext context,
    AsyncStatePresentation<T> presentation,
  ) {
    if (!handleEmpty || !presentation.isEmpty) return null;

    final EmptyStateBuilder? builder = emptyBuilder;

    if (builder != null) return builder(context);

    // Without an empty builder, the data goes to dataBuilder instead.
    return AsyncStateWidgetDefaults.maybeOf(context)?.emptyBuilder
        ?.call(context, isSliver);
  }
}
