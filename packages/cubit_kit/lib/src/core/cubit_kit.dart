import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:mutations/mutations.dart';

/// The app-wide configuration of cubit_kit.
///
/// Configuration is optional. When used, call [configure] once at startup,
/// before any Cubit or Bloc is created:
///
/// ```dart
/// void main() {
///   Bloc.observer = const AppBlocObserver();
///
///   CubitKit.configure(
///     errorInfoMapper: (error, stackTrace) {
///       if (error is AuthException) {
///         return ErrorInfo(message: error.message, code: error.code);
///       }
///       return ErrorInfo(message: error.toString());
///     },
///   );
///
///   runApp(const MyApp());
/// }
/// ```
abstract final class CubitKit {
  static bool _isConfigured = false;

  /// Configures every async state and mutation.
  ///
  /// - [errorInfoMapper] converts errors into the [ErrorInfo] of `AsyncError`
  ///   and `MutationError` states.
  /// - [mutationObserver] receives the lifecycle events, changes, and errors
  ///   of every mutation. `Bloc.observer` receives those of every Cubit and
  ///   Bloc.
  /// - [mutationConcurrency] is the policy of mutations that don't set their
  ///   own.
  ///
  /// This also configures the async_state and mutations packages, so don't
  /// call `configureAsyncState` or `configureMutations` as well.
  ///
  /// Throws a [StateError] when called more than once.
  static void configure({
    ErrorInfoMapper? errorInfoMapper,
    StateObserver? mutationObserver,
    MutationConcurrency mutationConcurrency = MutationConcurrency.parallel,
  }) {
    if (_isConfigured) {
      throw StateError('CubitKit has already been configured.');
    }

    configureAsyncState(errorInfoMapper: errorInfoMapper);
    configureMutations(
      observer: mutationObserver,
      errorInfoMapper: errorInfoMapper,
      concurrency: mutationConcurrency,
    );

    _isConfigured = true;
  }

  /// Resets the configuration, including that of async_state and mutations.
  ///
  /// This is intended for tests only.
  @visibleForTesting
  static void resetForTesting() {
    _isConfigured = false;
    // These belong to this test-only reset as well.
    // ignore: invalid_use_of_visible_for_testing_member
    resetAsyncStateForTesting();
    // ignore: invalid_use_of_visible_for_testing_member
    resetMutationsForTesting();
  }
}
