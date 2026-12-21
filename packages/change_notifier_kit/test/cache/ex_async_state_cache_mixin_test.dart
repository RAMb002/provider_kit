import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_notifiers.dart';

class _CachedNotifier extends TestAsyncStateNotifier<int>
    with ExAsyncStateCacheMixin<int> {
  _CachedNotifier() : super(const AsyncInitial<int>());

  final List<StateChange<AsyncState<int>>> changes =
      <StateChange<AsyncState<int>>>[];

  @override
  void onChange(StateChange<AsyncState<int>> change) {
    super.onChange(change);
    changes.add(change);
  }
}

void main() {
  test('starts empty', () {
    final _CachedNotifier notifier = _CachedNotifier();
    addTearDown(notifier.dispose);

    expect(notifier.exInitialState, isNull);
    expect(notifier.exLoadingState, isNull);
    expect(notifier.exDataState, isNull);
    expect(notifier.exDataStateObject, isNull);
    expect(notifier.exErrorState, isNull);
  });

  test('remembers the last state of each kind it left', () {
    final _CachedNotifier notifier = _CachedNotifier();
    addTearDown(notifier.dispose);
    final AsyncError<int> error = AsyncError<int>('boom', StackTrace.empty);

    notifier.emit(const AsyncLoading<int>('first'));
    notifier.emit(const AsyncData<int>(1));
    notifier.emit(error);
    notifier.emit(const AsyncLoading<int>('second'));
    notifier.emit(const AsyncData<int>(2));

    expect(notifier.exInitialState, const AsyncInitial<int>());
    expect(notifier.exLoadingState, const AsyncLoading<int>('second'));
    expect(notifier.exDataState, const AsyncData<int>(1));
    expect(notifier.exDataStateObject, 1);
    expect(notifier.exErrorState, same(error));
  });

  test('keeps calling the onChange of other classes', () {
    final _CachedNotifier notifier = _CachedNotifier();
    addTearDown(notifier.dispose);

    notifier.emit(const AsyncData<int>(1));

    expect(notifier.changes, <StateChange<AsyncState<int>>>[
      const StateChange<AsyncState<int>>(
        previous: AsyncInitial<int>(),
        next: AsyncData<int>(1),
      ),
    ]);
  });

  test('clearCache forgets every state', () {
    final _CachedNotifier notifier = _CachedNotifier();
    addTearDown(notifier.dispose);
    notifier.emit(const AsyncLoading<int>());
    notifier.emit(const AsyncData<int>(1));
    notifier.emit(AsyncError<int>('boom', StackTrace.empty));

    notifier.clearCache();

    expect(notifier.exInitialState, isNull);
    expect(notifier.exLoadingState, isNull);
    expect(notifier.exDataState, isNull);
    expect(notifier.exDataStateObject, isNull);
    expect(notifier.exErrorState, isNull);
  });

  test('clears the cache on disposal', () {
    final _CachedNotifier notifier = _CachedNotifier();
    notifier.emit(const AsyncData<int>(1));
    notifier.emit(const AsyncLoading<int>());

    notifier.dispose();

    expect(notifier.exInitialState, isNull);
    expect(notifier.exDataState, isNull);
  });
}
