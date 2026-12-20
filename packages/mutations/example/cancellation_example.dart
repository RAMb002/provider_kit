// Cancels outdated searches with Mutation.whenOutdated: each new query
// replaces the previous search, and its request stops instead of running to
// the end.
//
// Run: dart run example/cancellation_example.dart

import 'dart:async';

import 'package:mutations/mutations.dart';

Future<void> main() async {
  final Mutation<List<String>> search = Mutation<List<String>>(
    concurrency: MutationConcurrency.latestOnly,
  );

  // Three keystrokes in a row: the first two searches become outdated.
  final List<MutationResult<List<String>>> results = await Future.wait(
    <Future<MutationResult<List<String>>>>[
      for (final String query in <String>['d', 'da', 'dar'])
        search.run(() => searchProducts(query, cancelled: search.whenOutdated)),
    ],
  );

  for (final MutationResult<List<String>> result in results) {
    print(result);
  }
  print('State: ${search.state}');

  search.dispose();
}

/// Simulates a network request that stops when [cancelled] completes.
Future<List<String>> searchProducts(
  String query, {
  Future<void>? cancelled,
}) async {
  final Completer<List<String>> response = Completer<List<String>>();

  final Timer request = Timer(const Duration(milliseconds: 100), () {
    print('"$query": request completed');
    response.complete(<String>['$query shoes', '$query shirt']);
  });

  unawaited(
    cancelled?.then((void _) {
      if (response.isCompleted) return;
      print('"$query": request cancelled');
      request.cancel();
      response.completeError(StateError('The request was cancelled.'));
    }),
  );

  return response.future;
}

// Output:
// "d": request cancelled
// "da": request cancelled
// "dar": request completed
// MutationIgnored { reason: MutationIgnoreReason.replaced }
// MutationIgnored { reason: MutationIgnoreReason.replaced }
// MutationSucceeded { data: [dar shoes, dar shirt] }
// State: MutationSuccess { data: [dar shoes, dar shirt] }
