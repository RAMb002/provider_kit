import 'package:change_notifier_kit/change_notifier_kit.dart';

/// The device has no connection.
class OfflineException implements Exception {
  const OfflineException();
}

/// The server could not handle the request.
class ServerException implements Exception {
  const ServerException();
}

/// Turns the errors of the shop API into messages for the user.
ErrorInfo shopErrorInfo(Object error, StackTrace stackTrace) {
  return switch (error) {
    OfflineException() => const ErrorInfo(
      message: 'Check your connection and try again.',
      code: 'offline',
    ),
    ServerException() => const ErrorInfo(
      message: 'Our servers had a problem. Please try again.',
      code: 'server',
    ),
    _ => ErrorInfo(message: error.toString()),
  };
}
