import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';
import 'package:state_widgets/src/async_state/internal/async_state_details_resolver.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';

/// Calls the listener of an async widget that matches an
/// [AsyncStatePresentation].
///
/// Empty data is data here: there's no empty listener.
@internal
@immutable
final class AsyncStateListeners<T> {
  /// Creates the listeners of an async widget.
  const AsyncStateListeners({
    required this.onInitial,
    required this.onLoading,
    required this.onData,
    required this.onError,
  });

  /// Called for the initial state.
  final InitialStateListener? onInitial;

  /// Called for loading.
  final LoadingStateListener? onLoading;

  /// Called for data.
  final DataStateListener<T>? onData;

  /// Called for an error.
  final ErrorStateListener? onError;

  /// Calls the listener for [presentation], if there's one.
  ///
  /// Messages are only resolved for a listener that receives them.
  void notify(BuildContext context, AsyncStatePresentation<T> presentation) {
    switch (presentation.state) {
      case AsyncInitial<T>():
        onInitial?.call(context);

      case final AsyncLoading<T> loading:
        onLoading?.call(context, resolveLoadingDetails(context, loading));

      case final AsyncError<T> error:
        onError?.call(
          context,
          resolveErrorDetails(context, error, onRetry: presentation.onRetry),
        );

      case AsyncData<T>(:final T data):
        onData?.call(context, data);
    }
  }
}
