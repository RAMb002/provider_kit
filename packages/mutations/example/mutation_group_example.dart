// Deletes todos with a MutationGroup: one independent mutation per todo,
// disposed automatically once it's no longer used.
//
// Run: dart run example/mutation_group_example.dart

import 'package:mutations/mutations.dart';

Future<void> main() async {
  final MutationGroup<void> deleteTodo = MutationGroup<void>(
    keepAliveStates: <KeepAliveState>{KeepAliveState.error},
  );

  final Future<MutationResult<void>> first = deleteTodo(1)
      .run(() => deleteFromServer(1));
  final Future<MutationResult<void>> second = deleteTodo(2)
      .run(() => deleteFromServer(2));

  // Each todo has its own state.
  print('Todo 1: ${deleteTodo(1).state}, todo 3: ${deleteTodo(3).state}');

  await Future.wait(<Future<MutationResult<void>>>[first, second]);
  await Future<void>.delayed(Duration.zero);

  // The successful deletion was disposed, while the failed one is kept so
  // that its error can still be shown.
  print('Todo 1 is new again: ${deleteTodo(1).isIdle}');
  print('Todo 2: ${deleteTodo(2).state.mapOrNull(error: showError)}');

  deleteTodo.dispose();
}

String showError(MutationError<void> error) => 'Error: ${error.message}';

/// Simulates a network request that fails for todo 2.
Future<void> deleteFromServer(int id) async {
  await Future<void>.delayed(const Duration(milliseconds: 100));

  if (id == 2) throw StateError('Todo $id is locked.');
}

// Output:
// Todo 1: MutationLoading, todo 3: MutationIdle
// Todo 1 is new again: true
// Todo 2: Error: Bad state: Todo 2 is locked.
