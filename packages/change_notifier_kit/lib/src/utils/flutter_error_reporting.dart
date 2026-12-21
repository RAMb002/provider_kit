import 'package:flutter/foundation.dart';

/// Reports [error] to [FlutterError.reportError] as a ChangeNotifierKit error,
/// with [message] describing what was running.
@internal
void reportErrorToFlutter(
  Object error,
  StackTrace stackTrace, {
  required String message,
}) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'change_notifier_kit',
      context: ErrorDescription(message),
    ),
  );
}
