// Follows live messages with a StreamTask.
//
// Run: dart run example/stream_task_example.dart

import 'package:async_state/async_state.dart';

/// The state the task follows.
///
/// In an app, this lives in your state holder.
AsyncState<List<String>> messagesState = const AsyncLoading<List<String>>();

Future<void> main() async {
  final StreamTask<List<String>> messagesTask = StreamTask<List<String>>(
    build: watchMessages,
    getState: () => messagesState,
    setState: (AsyncState<List<String>> next) {
      messagesState = next;
      printState(next);
    },
  );

  printState(messagesState);
  messagesTask.startBuild();

  // Lets the stream deliver its messages.
  await Future<void>.delayed(const Duration(milliseconds: 500));

  messagesTask.dispose();
}

/// Prints [state] the way a screen would show it.
void printState(AsyncState<List<String>> state) {
  final String text = state.maybeWhen(
    dataState: (List<String> messages) => 'Messages: ${messages.join(' / ')}',
    orElse: () => 'Loading...',
  );

  print(text);
}

/// Simulates a chat room that receives new messages.
Stream<List<String>> watchMessages() async* {
  yield <String>['Hi'];

  await Future<void>.delayed(const Duration(milliseconds: 100));
  yield <String>['Hi', 'How are you?'];

  await Future<void>.delayed(const Duration(milliseconds: 100));
  yield <String>['Hi', 'How are you?', 'Great!'];
}

// Output:
// Loading...
// Messages: Hi
// Messages: Hi / How are you?
// Messages: Hi / How are you? / Great!
