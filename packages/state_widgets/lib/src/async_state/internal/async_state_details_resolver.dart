import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/async_state/async_state_details.dart';
import 'package:state_widgets/src/async_state/async_state_widget_defaults.dart';

/// The details of [loading], with its message resolved through [context].
@internal
LoadingStateDetails resolveLoadingDetails(
  BuildContext context,
  AsyncLoading<Object?> loading,
) {
  final String? message = loading.message;

  return LoadingStateDetails(
    message: message == null ? null : context.resolveMessage(message),
    progress: loading.progress,
  );
}

/// The details of [error], with its message resolved through [context].
///
/// [onRetry] replaces the error's own: the caller has already chosen how to
/// retry.
@internal
ErrorStateDetails resolveErrorDetails(
  BuildContext context,
  AsyncError<Object?> error, {
  required VoidCallback? onRetry,
}) {
  return ErrorStateDetails(
    errorInfo: _resolveErrorInfo(context, error.errorInfo),
    error: error.error,
    stackTrace: error.stackTrace,
    onRetry: onRetry,
  );
}

/// [errorInfo] with its message resolved, or [errorInfo] itself when the
/// message stays the same.
ErrorInfo _resolveErrorInfo(BuildContext context, ErrorInfo errorInfo) {
  final String message = context.resolveMessage(errorInfo.message);

  if (message == errorInfo.message) return errorInfo;

  return ErrorInfo(message: message, code: errorInfo.code);
}
