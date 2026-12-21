import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';

/// What the loading builders and listeners receive.
///
/// The [message] is resolved through `AsyncStateWidgetDefaults`'
/// `messageResolver`. A message no resolver handles is kept as it is.
@immutable
final class LoadingStateDetails {
  /// Creates the details of a loading state.
  const LoadingStateDetails({this.message, this.progress});

  /// The resolved loading message, or `null` when the state has none.
  final String? message;

  /// The progress of the operation, or `null` when the state has none.
  final double? progress;
}

/// What the error builders and listeners receive.
///
/// The message of [errorInfo] is resolved through `AsyncStateWidgetDefaults`'
/// `messageResolver`; its code is kept. The [AsyncError] itself isn't
/// changed.
@immutable
final class ErrorStateDetails {
  /// Creates the details of an error state.
  const ErrorStateDetails({
    required this.errorInfo,
    required this.error,
    required this.stackTrace,
    this.onRetry,
  });

  /// The error information, with its message resolved for display.
  final ErrorInfo errorInfo;

  /// The original error.
  final Object error;

  /// The stack trace of [error].
  final StackTrace stackTrace;

  /// Retries the failed operation, or `null` when there's nothing to retry.
  ///
  /// The error's own `onRetry` comes first. Otherwise, it refreshes the
  /// widget's source when the source implements [AsyncOperations], or calls
  /// `AsyncStateView.onRefresh`.
  final VoidCallback? onRetry;

  /// The resolved message of [errorInfo].
  String get message => errorInfo.message;

  /// The code of [errorInfo].
  String? get code => errorInfo.code;
}
