import 'package:async_state/src/task/async_operations.dart';
import 'package:meta/meta.dart';

/// A failure captured from one of the combined operations.
typedef _Failure = (Object error, StackTrace stackTrace);

/// The [AsyncOperations] returned by [AsyncOperations.combine].
///
/// Runs every operation together and reports the first failure in list order,
/// after all of them have finished.
@internal
final class CombinedAsyncOperations implements AsyncOperations {
  /// Combines [operations], copied so later changes to the source don't
  /// affect this object.
  CombinedAsyncOperations(Iterable<AsyncOperations> operations)
    : _operations = List<AsyncOperations>.unmodifiable(operations);

  final List<AsyncOperations> _operations;

  @override
  void startBuild() {
    for (final AsyncOperations operation in _operations) {
      operation.startBuild();
    }
  }

  @override
  Future<void> refresh() {
    return _runAll((AsyncOperations operation) => operation.refresh());
  }

  @override
  Future<void> rebuild() {
    return _runAll((AsyncOperations operation) => operation.rebuild());
  }

  @override
  Future<void> invalidate() {
    return _runAll((AsyncOperations operation) => operation.invalidate());
  }

  @override
  void stopBuild() {
    for (final AsyncOperations operation in _operations) {
      operation.stopBuild();
    }
  }

  /// Starts [run] for every operation, then waits for all of them.
  ///
  /// Every operation is started, even when an earlier one fails. Once all of
  /// them have finished, the first failure in list order is rethrown with its
  /// original stack trace.
  Future<void> _runAll(
    Future<void> Function(AsyncOperations operation) run,
  ) async {
    final List<Future<_Failure?>> results = <Future<_Failure?>>[
      for (final AsyncOperations operation in _operations)
        _captureFailure(Future<void>.sync(() => run(operation))),
    ];

    final List<_Failure?> failures = await Future.wait(results);

    for (final _Failure? failure in failures) {
      if (failure case (final Object error, final StackTrace stackTrace)) {
        Error.throwWithStackTrace(error, stackTrace);
      }
    }
  }

  /// Completes with the failure of [operation], or `null` when it succeeds.
  ///
  /// Handling every failure right away keeps failures that are not rethrown
  /// from being reported as unhandled.
  Future<_Failure?> _captureFailure(Future<void> operation) {
    return operation.then<_Failure?>(
      (void _) => null,
      onError: (Object error, StackTrace stackTrace) => (error, stackTrace),
    );
  }
}
