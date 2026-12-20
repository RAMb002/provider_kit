// Logs the lifecycle of every mutation with a StateObserver set through
// configureMutations.
//
// Run: dart run example/observer_example.dart

import 'package:mutations/mutations.dart';

final class LoggingObserver extends StateObserver {
  const LoggingObserver();

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    print(
      '${source.runtimeType}: '
      '${change.previous.runtimeType} -> ${change.next.runtimeType}',
    );
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    print('${source.runtimeType} failed: $error');
  }
}

Future<void> main() async {
  configureMutations(observer: const LoggingObserver());

  final Mutation<int> addToCart = Mutation<int>();

  await addToCart.run(() async => 3);
  await addToCart.run(() async => throw StateError('Out of stock.'));

  addToCart.dispose();
}

// Output:
// Mutation<int>: MutationIdle<int> -> MutationLoading<int>
// Mutation<int>: MutationLoading<int> -> MutationSuccess<int>
// Mutation<int>: MutationSuccess<int> -> MutationLoading<int>
// Mutation<int>: MutationLoading<int> -> MutationError<int>
// Mutation<int> failed: Bad state: Out of stock.
