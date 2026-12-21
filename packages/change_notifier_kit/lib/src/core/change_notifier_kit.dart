import 'package:async_state/async_state.dart';
import 'package:change_notifier_kit/src/core/internal/kit_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:mutations/mutations.dart';
import 'package:state_core/state_core.dart' as core show resolveErrorInfo;

/// The app-wide configuration of ChangeNotifierKit.
///
/// Configuration is optional. When used, call [configure] once at startup,
/// before any notifier or mutation is created:
///
/// ```dart
/// void main() {
///   ChangeNotifierKit.configure(
///     observer: DebugNotifierObserver(),
///     mutationConcurrency: MutationConcurrency.ignoreIfBusy,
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
abstract final class ChangeNotifierKit {
  /// Configures every notifier, async state, and mutation.
  ///
  /// - [errorInfoMapper] converts errors into the [ErrorInfo] of `AsyncError`
  ///   and `MutationError` states.
  /// - [observer] receives the lifecycle events, changes, and errors of every
  ///   notifier and mutation.
  /// - [mutationConcurrency] is the policy of mutations that don't set their
  ///   own.
  ///
  /// This also configures the async_state and mutations packages, so don't
  /// call `configureAsyncState` or `configureMutations` as well.
  ///
  /// Throws a [StateError] when called more than once.
  static void configure({
    ErrorInfoMapper? errorInfoMapper,
    StateObserver? observer,
    MutationConcurrency mutationConcurrency = MutationConcurrency.parallel,
  }) {
    if (KitSettings.isConfigured) {
      throw StateError('ChangeNotifierKit has already been configured.');
    }

    configureAsyncState(errorInfoMapper: errorInfoMapper);
    configureMutations(
      observer: observer,
      errorInfoMapper: errorInfoMapper,
      concurrency: mutationConcurrency,
    );

    KitSettings.observer = observer;
    KitSettings.errorInfoMapper = errorInfoMapper;
    KitSettings.mutationConcurrency = mutationConcurrency;
    KitSettings.isConfigured = true;
  }

  /// Converts [error] into [ErrorInfo] with the configured mapper.
  ///
  /// Without a mapper, or when the mapper throws, the message is
  /// `error.toString()`. A mapper failure is reported to the current zone.
  static ErrorInfo resolveErrorInfo(Object error, StackTrace stackTrace) {
    return core.resolveErrorInfo(
      error,
      stackTrace,
      mapper: KitSettings.errorInfoMapper,
    );
  }

  /// The policy of mutations that don't set their own.
  static MutationConcurrency get defaultMutationConcurrency {
    return KitSettings.mutationConcurrency;
  }

  /// Resets the configuration, including that of async_state and mutations.
  ///
  /// This is intended for tests only.
  @visibleForTesting
  static void resetForTesting() {
    KitSettings.reset();
    // These belong to this test-only reset as well.
    // ignore: invalid_use_of_visible_for_testing_member
    resetAsyncStateForTesting();
    // ignore: invalid_use_of_visible_for_testing_member
    resetMutationsForTesting();
  }
}
