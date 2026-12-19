import 'dart:async';

import 'package:meta/meta.dart';
import 'package:state_core/state_core.dart';

import 'package:async_state/src/state/async_state.dart';

/// The mapper set through [configureAsyncState], if any.
ErrorInfoMapper? _errorInfoMapper;

bool _isConfigured = false;

/// {@template async_state.configure}
/// Configures global behavior for async states.
///
/// Configuration is optional; built-in defaults apply when this function is
/// not called. If called, it must be called only once, typically during
/// application startup. Subsequent calls throw a [StateError].
///
/// [errorInfoMapper] converts errors into the [ErrorInfo] of every
/// [AsyncError] created without explicit error information, including the
/// error states published by tasks. When omitted, the error's string
/// representation is used as the message.
///
/// ### Example
///
/// ```dart
/// void main() {
///   configureAsyncState(
///     errorInfoMapper: (error, stackTrace) {
///       if (error is AuthException) {
///         return ErrorInfo(
///           message: error.message ?? 'Authentication failed.',
///           code: error.code,
///         );
///       }
///
///       return ErrorInfo(message: error.toString());
///     },
///   );
///
///   // Start the application.
/// }
/// ```
/// {@endtemplate}
void configureAsyncState({ErrorInfoMapper? errorInfoMapper}) {
  if (_isConfigured) {
    throw StateError('Async state has already been configured.');
  }

  _errorInfoMapper = errorInfoMapper;
  _isConfigured = true;
}

/// Resets the configuration set through [configureAsyncState].
///
/// This function is strictly intended for test code and should not be used by
/// application code.
@visibleForTesting
void resetAsyncStateForTesting() {
  _errorInfoMapper = null;
  _isConfigured = false;
}

/// Converts an error and its [StackTrace] into [ErrorInfo].
///
/// Uses the [ErrorInfoMapper] set through [configureAsyncState].
///
/// If the configured mapper throws, the mapper's failure is reported to the
/// current [Zone] as an uncaught error, and a default [ErrorInfo] is created
/// from the original error instead. A mapper failure therefore never
/// interrupts error handling.
@internal
ErrorInfo resolveAsyncErrorInfo(Object error, StackTrace stackTrace) {
  return resolveErrorInfo(error, stackTrace, mapper: _errorInfoMapper);
}
