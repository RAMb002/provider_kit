// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/spy_observer.dart';
import '../helpers/test_notifiers.dart';

class _ThrowingEquality {
  @override
  bool operator ==(Object other) => throw StateError('equality failed');

  @override
  int get hashCode => 0;
}

class _ErrorRecordingNotifier extends StateNotifier<_ThrowingEquality> {
  _ErrorRecordingNotifier(super.state);

  final List<Object> errors = <Object>[];

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    errors.add(error);
  }
}

class _SetsStateInDispose extends StateNotifier<int> {
  _SetsStateInDispose() : super(0);

  @override
  void dispose() {
    state = 1;
    super.dispose();
  }
}

void main() {
  setUp(ChangeNotifierKit.resetForTesting);

  test('starts with the given state', () {
    final TestStateNotifier<String> notifier = TestStateNotifier<String>('a');
    addTearDown(notifier.dispose);

    expect(notifier.state, 'a');
  });

  test('notifies the listeners and the observer of a new state', () {
    final SpyObserver observer = SpyObserver();
    ChangeNotifierKit.configure(observer: observer);
    final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);
    addTearDown(notifier.dispose);
    int notifications = 0;
    notifier.addListener(() => notifications++);

    notifier.emit(1);

    expect(notifier.state, 1);
    expect(notifications, 1);
    expect(observer.valuesOf('change'), <Object?>[
      const StateChange<int>(previous: 0, next: 1),
    ]);
  });

  test('ignores a state equal to the current one', () {
    final SpyObserver observer = SpyObserver();
    ChangeNotifierKit.configure(observer: observer);
    final TestStateNotifier<int> notifier = TestStateNotifier<int>(0);
    addTearDown(notifier.dispose);
    int notifications = 0;
    notifier.addListener(() => notifications++);

    notifier.emit(0);

    expect(notifications, 0);
    expect(observer.valuesOf('change'), isEmpty);
  });

  test('dispatches and rethrows an error thrown while setting the state', () {
    final _ThrowingEquality initial = _ThrowingEquality();
    final _ErrorRecordingNotifier notifier = _ErrorRecordingNotifier(initial);
    addTearDown(notifier.dispose);

    expect(() => notifier.state = _ThrowingEquality(), throwsStateError);
    expect(notifier.errors.single, isA<StateError>());
    expect(notifier.state, same(initial));
  });

  test('throws when the state is set after disposal', () {
    final TestStateNotifier<int> notifier = TestStateNotifier<int>(0)
      ..dispose();

    expect(() => notifier.emit(1), throwsFlutterError);
    expect(notifier.state, 0);
  });

  test('accepts a state set while disposing, before super.dispose', () {
    final _SetsStateInDispose notifier = _SetsStateInDispose();

    notifier.dispose();

    expect(notifier.state, 1);
  });

  test('describes itself with its state', () {
    final TestStateNotifier<String> notifier = TestStateNotifier<String>('hi');
    addTearDown(notifier.dispose);

    expect(
      notifier.toString(),
      matches(RegExp(r'^TestStateNotifier<String>#\w+\(hi\)$')),
    );
  });
}
