import 'package:meta/meta.dart';
import 'package:state_core/state_core.dart';

import 'package:mutations/src/mutation.dart';

/// The observer set through [configureMutations], if any.
StateObserver? _observer;

/// The mapper set through [configureMutations], if any.
ErrorInfoMapper? _errorInfoMapper;

/// The policy set through [configureMutations].
MutationConcurrency _concurrency = MutationConcurrency.parallel;

bool _isConfigured = false;

/// Configures global behavior for mutations.
///
/// Configuration is optional; built-in defaults apply when this function is
/// not called. If called, it must be called only once, typically during
/// application startup. Subsequent calls throw a [StateError].
///
/// [observer] receives the creation, state changes, failed executions, and
/// disposal of every mutation. When omitted, nothing observes mutations.
///
/// [errorInfoMapper] converts the errors of failed executions into the
/// [ErrorInfo] of their [MutationError] and [MutationErrored]. When omitted,
/// the error's string representation is used as the message.
///
/// [concurrency] is the policy of every [Mutation] and [MutationGroup]
/// created without one. It defaults to [MutationConcurrency.parallel].
///
/// ### Example
///
/// ```dart
/// void main() {
///   configureMutations(
///     observer: const LoggingObserver(),
///     errorInfoMapper: (Object error, StackTrace stackTrace) {
///       if (error is AuthException) {
///         return const ErrorInfo(
///           message: 'Authentication failed.',
///           code: 'authentication_failed',
///         );
///       }
///
///       return ErrorInfo(message: error.toString());
///     },
///     concurrency: MutationConcurrency.ignoreIfBusy,
///   );
///
///   // Start the application.
/// }
/// ```
void configureMutations({
  StateObserver? observer,
  ErrorInfoMapper? errorInfoMapper,
  MutationConcurrency concurrency = MutationConcurrency.parallel,
}) {
  if (_isConfigured) {
    throw StateError('Mutations have already been configured.');
  }

  _observer = observer;
  _errorInfoMapper = errorInfoMapper;
  _concurrency = concurrency;
  _isConfigured = true;
}

/// Resets the configuration set through [configureMutations].
///
/// This function is strictly intended for test code and should not be used by
/// application code.
@visibleForTesting
void resetMutationsForTesting() {
  _observer = null;
  _errorInfoMapper = null;
  _concurrency = MutationConcurrency.parallel;
  _isConfigured = false;
}

/// The observer of every mutation, or `null` when nothing observes.
///
/// Set through [configureMutations].
@internal
StateObserver? get mutationObserver => _observer;

/// The policy of mutations created without one.
///
/// Set through [configureMutations], and [MutationConcurrency.parallel] by
/// default.
@internal
MutationConcurrency get defaultMutationConcurrency => _concurrency;

/// Converts an error and its [StackTrace] into [ErrorInfo].
///
/// Uses the [ErrorInfoMapper] set through [configureMutations].
///
/// If the configured mapper throws, the mapper's failure is reported to the
/// current zone as an uncaught error, and a default [ErrorInfo] is created
/// from the original error instead. A mapper failure therefore never
/// interrupts error handling.
@internal
ErrorInfo resolveMutationErrorInfo(Object error, StackTrace stackTrace) {
  return resolveErrorInfo(error, stackTrace, mapper: _errorInfoMapper);
}
