// Creates a todo with a Mutation and prints every state it publishes.
//
// Run: dart run example/mutations_example.dart

import 'package:mutations/mutations.dart';

Future<void> main() async {
  final Mutation<String> createTodo = Mutation<String>();

  final StateSubscription subscription = createTodo.subscribe(printState);

  printState(createTodo.state);

  await createTodo.run(() => saveTodo('Buy milk'));
  await createTodo.run(() => saveTodo(''));

  subscription.cancel();
  createTodo.dispose();
}

/// Prints [state] the way a save button would show it.
void printState(MutationState<String> state) {
  final String text = state.when(
    idle: () => 'Save',
    loading: () => 'Saving...',
    success: (String title) => 'Saved "$title"',
    error: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
        'Error: ${errorInfo.message}',
  );

  print(text);
}

/// Simulates a network request.
Future<String> saveTodo(String title) async {
  await Future<void>.delayed(const Duration(milliseconds: 100));

  if (title.isEmpty) throw const FormatException('A todo needs a title.');

  return title;
}

// Output:
// Save
// Saving...
// Saved "Buy milk"
// Saving...
// Error: FormatException: A todo needs a title.
