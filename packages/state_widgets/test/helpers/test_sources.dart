import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:state_widgets/state_widgets.dart';

/// A [StateSource] for tests.
///
/// Setting [state] to a different value notifies the subscribers in the
/// order they subscribed, with the current state. A subscriber that throws is
/// reported to Flutter and doesn't stop the others.
class TestSource<T> implements StateSource<T> {
  /// Creates a source holding [state].
  TestSource(T state) : _state = state;

  T _state;

  bool _isDisposed = false;

  final List<_Subscriber<T>> _subscribers = [];

  /// The number of active subscriptions.
  int get subscriberCount => _subscribers.length;

  /// Whether any subscription is active.
  bool get hasSubscribers => _subscribers.isNotEmpty;

  @override
  T get state => _state;

  /// Sets the state, and notifies the subscribers when it changed.
  set state(T value) {
    assert(!_isDisposed, 'TestSource<$T> was used after being disposed.');

    if (_isDisposed || _state == value) return;

    _state = value;
    notify();
  }

  /// Notifies the subscribers with the current state, even when it didn't
  /// change.
  void notify() {
    final List<_Subscriber<T>> subscribers = List.of(_subscribers);

    for (final _Subscriber<T> subscriber in subscribers) {
      if (subscriber.isCancelled) continue;

      try {
        subscriber.listener(_state);
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'state_widgets test',
          ),
        );
      }
    }
  }

  /// Drops every subscription. The source must not be used afterwards.
  void dispose() {
    _isDisposed = true;
    _subscribers.clear();
  }

  @override
  String toString() => '${describeIdentity(this)}($state)';

  @override
  StateSubscription subscribe(StateSourceListener<T> listener) {
    final _Subscriber<T> subscriber = _Subscriber(listener);
    _subscribers.add(subscriber);

    return StateSubscription(() {
      subscriber.isCancelled = true;
      _subscribers.remove(subscriber);
    });
  }
}

final class _Subscriber<T> {
  _Subscriber(this.listener);

  final StateSourceListener<T> listener;

  bool isCancelled = false;
}

/// A counter that steps by one.
class CounterSource extends TestSource<int> {
  /// Creates a counter starting at [initial].
  CounterSource([super.initial = 0]);

  /// Adds one to the count.
  void increment() => state = state + 1;
}

/// A source of [AsyncState] for tests, which starts in [AsyncInitial].
class TestAsyncSource<T> extends TestSource<AsyncState<T>> {
  /// Creates a source holding [initial], or [AsyncInitial] without it.
  TestAsyncSource([AsyncState<T>? initial]) : super(initial ?? AsyncInitial());

  /// Sets the state. An equal state doesn't notify.
  void emit(AsyncState<T> next) => state = next;
}

/// A source of [AsyncState] that implements [AsyncOperations], and counts
/// the calls to [refresh] and [rebuild].
class ReloadableAsyncSource<T> extends TestAsyncSource<T>
    implements AsyncOperations {
  /// Creates a source holding [initial], or [AsyncInitial] without it.
  ReloadableAsyncSource([super.initial]);

  /// The number of calls to [refresh].
  int refreshCount = 0;

  /// The number of calls to [rebuild].
  int rebuildCount = 0;

  @override
  Future<void> refresh() async => refreshCount++;

  @override
  Future<void> rebuild() async => rebuildCount++;

  @override
  Future<void> invalidate() async {}

  @override
  void startBuild() {}

  @override
  void stopBuild() {}
}

/// A source of [AsyncState] whose [refresh] and [rebuild] fail.
class FailingAsyncSource<T> extends TestAsyncSource<T>
    implements AsyncOperations {
  /// Creates a source holding [initial], or [AsyncInitial] without it.
  FailingAsyncSource([super.initial]);

  @override
  Future<void> refresh() async => throw StateError('refresh failed');

  @override
  Future<void> rebuild() async => throw StateError('rebuild failed');

  @override
  Future<void> invalidate() async {}

  @override
  void startBuild() {}

  @override
  void stopBuild() {}
}

/// A source whose state a [FutureTask] loads with [load], as an app's own
/// state holder would.
class TaskSource<T> extends TestAsyncSource<T> implements AsyncOperations {
  /// Creates a source and starts loading.
  TaskSource(Future<T> Function() load) {
    _task = FutureTask<T>(
      build: load,
      getState: () => state,
      setState: (next) => state = next,
    )..startBuild();
  }

  late final FutureTask<T> _task;

  @override
  Future<void> refresh() => _task.refresh();

  @override
  Future<void> rebuild() => _task.rebuild();

  @override
  Future<void> invalidate() => _task.invalidate();

  @override
  void startBuild() => _task.startBuild();

  @override
  void stopBuild() => _task.stopBuild();

  @override
  void dispose() {
    _task.dispose();
    super.dispose();
  }
}

/// A state with several parts, for selecting one of them through `.combine`.
@immutable
class CombinedData {
  const CombinedData({
    this.filter = '',
    this.query = '',
    this.data = const <String>[],
  });

  final String filter;
  final String query;
  final List<String> data;

  CombinedData copyWith({String? filter, String? query, List<String>? data}) {
    return CombinedData(
      filter: filter ?? this.filter,
      query: query ?? this.query,
      data: data ?? this.data,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CombinedData &&
        other.filter == filter &&
        other.query == query &&
        identical(other.data, data);
  }

  @override
  int get hashCode => Object.hash(filter, query, identityHashCode(data));
}
