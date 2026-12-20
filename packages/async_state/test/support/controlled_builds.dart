import 'dart:async';

/// A build function whose calls the test completes manually.
///
/// Each call returns a new pending future, recorded in [calls].
final class ControlledBuilds<T> {
  /// The completers of every call, in call order.
  final List<Completer<T>> calls = [];

  /// The number of calls so far.
  int get count => calls.length;

  /// The completer of the latest call.
  Completer<T> get last => calls.last;

  Future<T> call() {
    final Completer<T> completer = Completer<T>();
    calls.add(completer);
    return completer.future;
  }
}
