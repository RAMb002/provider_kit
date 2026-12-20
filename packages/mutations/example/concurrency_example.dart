// Runs three overlapping executions under each MutationConcurrency policy.
//
// Run: dart run example/concurrency_example.dart

import 'package:mutations/mutations.dart';

Future<void> main() async {
  for (final MutationConcurrency policy in MutationConcurrency.values) {
    await runThreeSaves(policy);
  }
}

/// Starts three saves at once and prints the result of each.
Future<void> runThreeSaves(MutationConcurrency policy) async {
  final Mutation<int> save = Mutation<int>(concurrency: policy);

  final List<MutationResult<int>> results = await Future.wait(
    <Future<MutationResult<int>>>[
      for (int draft = 1; draft <= 3; draft++) save.run(() => saveDraft(draft)),
    ],
  );

  final List<String> outcomes = <String>[
    for (final MutationResult<int> result in results)
      result.when(
        succeeded: (int draft) => 'saved',
        errored: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
            'failed',
        ignored: (MutationIgnoreReason reason) => reason.name,
      ),
  ];

  print('${policy.name}: ${outcomes.join(', ')} -> state ${save.state}');

  save.dispose();
}

/// Simulates a network request.
Future<int> saveDraft(int draft) async {
  await Future<void>.delayed(const Duration(milliseconds: 50));
  return draft;
}

// Output:
// parallel: saved, saved, saved -> state MutationSuccess { data: 3 }
// latestOnly: replaced, replaced, saved -> state MutationSuccess { data: 3 }
// ignoreIfBusy: saved, busy, busy -> state MutationSuccess { data: 1 }
// queue: saved, saved, saved -> state MutationSuccess { data: 3 }
