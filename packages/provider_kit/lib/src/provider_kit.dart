import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter/foundation.dart';

/// The app-wide configuration of ProviderKit.
///
/// Configuration is optional. When used, call [configure] once at startup,
/// before any notifier or mutation is created:
///
/// ```dart
/// void main() {
///   ProviderKit.configure(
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
///
/// It's the same as [ChangeNotifierKit.configure], which configures every
/// notifier, async state, and mutation.
abstract final class ProviderKit {
  /// Configures every notifier, async state, and mutation.
  ///
  /// - [errorInfoMapper] converts errors into the [ErrorInfo] of `AsyncError`
  ///   and `MutationError` states.
  /// - [observer] receives the lifecycle events, changes, and errors of every
  ///   notifier and mutation.
  /// - [mutationConcurrency] is the policy of mutations that don't set their
  ///   own.
  ///
  /// Throws a [StateError] when called more than once.
  static void configure({
    ErrorInfoMapper? errorInfoMapper,
    StateObserver? observer,
    MutationConcurrency mutationConcurrency = MutationConcurrency.parallel,
  }) {
    ChangeNotifierKit.configure(
      errorInfoMapper: errorInfoMapper,
      observer: observer,
      mutationConcurrency: mutationConcurrency,
    );
  }

  /// Converts [error] into [ErrorInfo] with the configured mapper.
  ///
  /// Without a mapper, or when the mapper throws, the message is
  /// `error.toString()`. A mapper failure is reported to the current zone.
  static ErrorInfo resolveErrorInfo(Object error, StackTrace stackTrace) {
    return ChangeNotifierKit.resolveErrorInfo(error, stackTrace);
  }

  /// The policy of mutations that don't set their own.
  static MutationConcurrency get defaultMutationConcurrency {
    return ChangeNotifierKit.defaultMutationConcurrency;
  }

  /// Resets the configuration, so [configure] can be called again.
  ///
  /// This is intended for tests only.
  @visibleForTesting
  static void resetForTesting() {
    // This forwards the same test-only reset.
    // ignore: invalid_use_of_visible_for_testing_member
    ChangeNotifierKit.resetForTesting();
  }
}
