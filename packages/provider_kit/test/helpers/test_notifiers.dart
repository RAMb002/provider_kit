import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:provider_kit/provider_kit.dart';

/// Counts the active subscriptions of a source.
final class SubscriptionCount {
  int _count = 0;

  /// The number of active subscriptions.
  int get count => _count;

  /// Counts [subscription] until it's cancelled.
  StateSubscription track(StateSubscription subscription) {
    _count++;

    return StateSubscription(() {
      _count--;
      subscription.cancel();
    });
  }
}

/// A counter that counts its subscriptions.
class CounterNotifier extends StateNotifier<int> {
  CounterNotifier([super.initialState = 0]);

  final SubscriptionCount _subscriptions = SubscriptionCount();

  /// The number of active subscriptions.
  int get subscriberCount => _subscriptions.count;

  void increment() => state++;

  void set(int value) => state = value;

  @override
  StateSubscription subscribe(StateSourceListener<int> listener) {
    return _subscriptions.track(super.subscribe(listener));
  }
}

/// A field that counts its subscriptions.
class CountedField<T> extends StateField<T> {
  CountedField(super.state);

  final SubscriptionCount _subscriptions = SubscriptionCount();

  /// The number of active subscriptions.
  int get subscriberCount => _subscriptions.count;

  @override
  StateSubscription subscribe(StateSourceListener<T> listener) {
    return _subscriptions.track(super.subscribe(listener));
  }
}

/// A notifier that holds sources of its own: a mutation and a field.
///
/// Two instances stand for two provided objects of the same type, such as a
/// movie and a series shown by the same screen.
class MediaNotifier extends StateNotifier<String> {
  MediaNotifier(super.initialState);

  final Mutation<void> save = Mutation();

  final CountedField<int> rating = CountedField(0);

  final SubscriptionCount _subscriptions = SubscriptionCount();

  /// The number of active subscriptions to this notifier itself.
  int get subscriberCount => _subscriptions.count;

  void rename(String title) => state = title;

  @override
  StateSubscription subscribe(StateSourceListener<String> listener) {
    return _subscriptions.track(super.subscribe(listener));
  }

  @override
  void dispose() {
    save.dispose();
    rating.dispose();
    super.dispose();
  }
}

/// A second provided type, holding a field of its own.
class ProfileNotifier extends StateNotifier<int> {
  ProfileNotifier([super.initialState = 0]);

  final CountedField<int> level = CountedField(10);

  final SubscriptionCount _subscriptions = SubscriptionCount();

  /// The number of active subscriptions to this notifier itself.
  int get subscriberCount => _subscriptions.count;

  void set(int value) => state = value;

  @override
  StateSubscription subscribe(StateSourceListener<int> listener) {
    return _subscriptions.track(super.subscribe(listener));
  }

  @override
  void dispose() {
    level.dispose();
    super.dispose();
  }
}

/// A plain `ChangeNotifier`, which isn't a source, holding a field.
class SettingsNotifier extends ChangeNotifier {
  final CountedField<bool> darkMode = CountedField(false);

  /// Notifies the listeners without changing anything the field holds.
  void touch() => notifyListeners();

  @override
  void dispose() {
    darkMode.dispose();
    super.dispose();
  }
}

/// A notifier that a `ChangeNotifierProxyProvider` updates.
class ProxyNotifier extends StateNotifier<int> {
  ProxyNotifier([super.initialState = 0]);

  int input = 0;

  bool isDisposed = false;

  void set(int value) => state = value;

  @override
  void dispose() {
    isDisposed = true;
    super.dispose();
  }
}

/// An async notifier that counts its builds and subscriptions.
///
/// It loads [items], or throws [failure] when it's set.
class CatalogNotifier extends FutureNotifier<List<String>> {
  CatalogNotifier(this.items);

  List<String> items;

  Object? failure;

  int buildCount = 0;

  final SubscriptionCount _subscriptions = SubscriptionCount();

  /// The number of active subscriptions.
  int get subscriberCount => _subscriptions.count;

  @override
  Future<List<String>> build() async {
    buildCount++;
    final Object? error = failure;
    if (error != null) throw error;
    return items;
  }

  /// Publishes [data] without building.
  void emit(List<String> data) => setData(data);

  @override
  StateSubscription subscribe(
    StateSourceListener<AsyncState<List<String>>> listener,
  ) {
    return _subscriptions.track(super.subscribe(listener));
  }
}

/// An `AsyncStateNotifier` whose state is set by the test.
class FeedNotifier extends AsyncStateNotifier<String> {
  FeedNotifier(super.initialState);

  final SubscriptionCount _subscriptions = SubscriptionCount();

  /// The number of active subscriptions.
  int get subscriberCount => _subscriptions.count;

  bool isDisposed = false;

  void emit(AsyncState<String> next) => state = next;

  @override
  StateSubscription subscribe(
    StateSourceListener<AsyncState<String>> listener,
  ) {
    return _subscriptions.track(super.subscribe(listener));
  }

  @override
  void dispose() {
    isDisposed = true;
    super.dispose();
  }
}

/// Holds an async notifier, so a lookup reads a source the provided object
/// holds.
class FeedOwner extends ChangeNotifier {
  FeedOwner(String data) : feed = FeedNotifier(AsyncData(data));

  final FeedNotifier feed;

  /// Notifies without changing anything.
  void touch() => notifyListeners();

  @override
  void dispose() {
    feed.dispose();
    super.dispose();
  }
}

/// A run of a mutation that the test finishes when it decides.
final class PendingRun {
  PendingRun(Mutation<void> mutation) {
    _outcome = mutation.run(() => _completer.future);
  }

  final Completer<void> _completer = Completer();

  late final Future<MutationResult<void>> _outcome;

  /// Finishes the run, and waits until the mutation published its outcome.
  Future<void> finish() async {
    _completer.complete();
    await _outcome;
  }
}
