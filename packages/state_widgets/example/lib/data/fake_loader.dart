import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';

const List<String> fruits = ['Apple', 'Banana', 'Cherry', 'Mango'];

const List<String> vegetables = ['Carrot', 'Potato', 'Spinach'];

/// Emits [AsyncLoading], then [items] after a second, or an [AsyncError]
/// when [fail] is `true`. The error retries by loading [items] again.
Future<void> loadItems(
  ValueSetter<AsyncState<List<String>>> emit,
  List<String> items, {
  bool fail = false,
}) async {
  emit(const AsyncLoading('Loading...'));
  await Future.delayed(const Duration(seconds: 1));

  if (fail) {
    emit(
      AsyncError(
        Exception('Load failed'),
        StackTrace.current,
        errorInfo: const ErrorInfo(message: 'Could not load the items.'),
        onRetry: () => loadItems(emit, items),
      ),
    );
  } else {
    emit(AsyncData(items));
  }
}
