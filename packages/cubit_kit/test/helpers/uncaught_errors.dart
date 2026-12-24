import 'dart:async';

/// Runs [body], and returns the errors that nothing caught.
///
/// Fails when [body] does, such as with a failed expectation.
Future<List<Object>> runCatchingUncaught(Future<void> Function() body) async {
  final List<Object> uncaught = [];
  final Completer<void> done = Completer();

  // An error can't leave the guarded zone through the future of body.
  runZonedGuarded(
    () => body().then(done.complete, onError: done.completeError),
    (error, stackTrace) => uncaught.add(error),
  );
  await done.future;

  return uncaught;
}
