# change_notifier_kit in depth

The [README](../README.md) gets you started. This guide follows an async notifier through its life, from its first build to its last error, for when you need the exact behavior.

- [Starting](#starting)
- [Reloading](#reloading)
- [Setting the state](#setting-the-state)
- [Outdated work](#outdated-work)
- [Error handling](#error-handling)
- [Showing the previous data](#showing-the-previous-data)
- [Reusable mixins](#reusable-mixins)
- [Hooks and the observer](#hooks-and-the-observer)
- [Custom notifiers](#custom-notifiers)

## Starting

A `FutureNotifier` or `StreamNotifier` starts in `AsyncLoading`, and runs its first build in a microtask, right after it is created.

To show something before the first result, such as cached data, pass it as `initialState`. Data and a custom loading state stay on screen while the first build runs. To wait instead, set `startInitialBuild` to `false`: the notifier starts in `AsyncInitial`, and loads once you call `startBuild()`. `loadingMessage` sets the message of every loading state the builds show.

For setup that needs the finished notifier, override `onInitialize`. It runs once, right before the first build:

```dart
@override
void onInitialize() {
  super.onInitialize();
  analytics.log('Products opened');
}
```

A `StreamNotifier` cancels its previous subscription before each build. When its stream ends, the state stays as it is.

## Reloading

`refresh()` runs the build again with the same inputs, such as on pull to refresh. The current data stays on screen until the new result replaces it, and a refresh during a running build joins that build instead of starting another.

`invalidate()` marks the data as out of date and loads it again. The current data stays on screen too, but a running build is replaced, because it may have read the data before the change:

```dart
Future<void> addProduct(Product product) async {
  await repository.addProduct(product);
  await invalidate();
}
```

`rebuild()` is for when an input of the build changed, such as a search query. It shows loading right away, and replaces the running build. To keep the previous results on screen until the new ones arrive, call `invalidate()` instead.

`stopBuild()` stops the running build, and the state stays as it is. `startBuild()` starts loading again, and keeps the current data on screen until the new data arrives. For example, stop a `StreamNotifier` while the app is in the background:

```dart
void onAppHidden() => stopBuild();

void onAppVisible() => startBuild();
```

> **Note:** `startBuild()` listens to a new stream. Events that were sent while it was stopped are missed, unless the source sends them again.

`startBuild()` does nothing when a build has already started, even if that build failed. `invalidate()` loads nothing before the first build, or after `stopBuild()`, because the next build reads the changed data anyway.

`refresh()`, `invalidate()`, and `rebuild()` return a future that completes with the latest build, and fails with its error. You can ignore the future. When you pass it to code that does not handle errors, such as `RefreshIndicator`, catch the error. The current data stays on screen, so this is also the place to tell the user:

```dart
RefreshIndicator(
  onRefresh: () async {
    try {
      await productsNotifier.refresh();
    } on Object {
      if (context.mounted) showMessage(context, "Couldn't refresh");
    }
  },
  child: ProductList(products),
);
```

Every async notifier implements `AsyncOperations`, so code that only loads it can depend on that interface.

## Setting the state

Inside the notifier, set the state with `state =`, or with a helper:

- `setInitial()` and `setData(data)` set those states.
- `setLoading()` sets a loading state, with `loadingMessage` unless you pass a `message`, and an optional `progress`.
- `setError(error, stackTrace)` sets an error that retries with `refresh()`, and reports it to `onError` and the observer.

While a build runs, a state it sets is applied only if the build is still current. Once a newer build replaces it, its states are ignored, so a slow response never overwrites a newer one.

## Outdated work

A build is outdated once `invalidate()` or `rebuild()` replaces it, `stopBuild()` stops it, or the notifier is disposed. Its result is ignored, but its request still runs to the end. To stop it, listen to `whenOutdated` inside `build`:

```dart
@override
Future<List<Product>> build() async {
  final CancelToken cancelToken = CancelToken();
  whenOutdated.then((_) => cancelToken.cancel());
  return repository.search(_query, cancelToken: cancelToken);
}
```

Work outside `build`, such as loading the next page, can be outdated too. Capture a `token()` before it starts, and check it after each await:

```dart
Future<void> loadMore() async {
  final AsyncTaskToken token = this.token();
  final List<Product> next = await repository.fetchNextPage();
  if (token.isOutdated) return;
  setData([...data, ...next]);
}
```

A refresh that was already running when you captured the token does not make it outdated. [Pagination](recipes.md#pagination) compares the data instead, which covers that case too.

## Error handling

When a build fails with nothing on screen yet, the notifier shows an `AsyncError` with a retry. When it already has data or an error, that state is kept, so a failed refresh does not hide what is on screen.

Either way, the failure is reported. The observer receives every failure, including those that kept the data. The `onError` hook runs only for failures that became the error state, and for `setError`, so you can react to what the user sees:

```dart
@override
void onError(Object error, StackTrace stackTrace) {
  super.onError(error, stackTrace);
  analytics.logError(error);
}
```

An `AsyncError` that you set yourself with `state =` is not reported, because it is not a failure of the notifier.

## Showing the previous data

`rebuild()` shows loading, which clears the screen while a new search runs. To show the previous results together with a loading indicator, add `ExAsyncStateCacheMixin`. It remembers the previous initial, loading, data, and error state of the notifier:

```dart
class SearchNotifier extends FutureNotifier<List<Product>>
    with ExAsyncStateCacheMixin<List<Product>> {
  // ...
}
```

Then show the remembered data while loading:

```dart
AsyncStateBuilder(
  source: (context) => searchNotifier,
  loadingBuilder: (context, details) {
    final List<Product>? previous = searchNotifier.exDataStateObject;
    return previous == null
        ? const Center(child: CircularProgressIndicator())
        : ProductList(previous, isUpdating: true);
  },
  dataBuilder: (context, products, child) => ProductList(products),
);
```

Read the remembered states from `exInitialState`, `exLoadingState`, `exDataState`, and `exErrorState`. They are cleared by `clearCache()`, and when the notifier is disposed.

## Reusable mixins

`AsyncNotifier` is the shared base of `FutureNotifier` and `StreamNotifier`, so a mixin on it works with both. For example, to refresh a failed notifier when the device is back online:

```dart
mixin RefreshWhenOnline<T> on AsyncNotifier<T> {
  @override
  void onInitialize() {
    super.onInitialize();
    connectivity.onlineChanges.listen(_onOnlineChanged).disposeWith(this);
  }

  void _onOnlineChanged(bool isOnline) {
    if (isOnline && state.isError) refresh();
  }
}

class ProductsNotifier extends FutureNotifier<List<Product>>
    with RefreshWhenOnline<List<Product>> {
  // ...
}
```

Always call `super`. To do something on every refresh, override `refresh()`. The retry button, `invalidate()`, and `ensureLoaded()` use the override too.

For the same feature on a task, write the mixin on `AsyncTask`. See [Lifecycle mixins](https://pub.dev/packages/async_state#lifecycle-mixins) in the async_state documentation for details.

## Hooks and the observer

Every notifier can override two hooks: `onChange`, which runs before its state changes, and `onError`. The observer you set with `ChangeNotifierKit.configure` receives the same events from every notifier and mutation, plus their creation and disposal.

An exception thrown by a hook or the observer is reported to `FlutterError.onError`. It never stops the state update.

## Custom notifiers

To write your own notifier with the same hooks and observer reporting, extend `NotifierBase` from the base library:

```dart
import 'package:change_notifier_kit/change_notifier_kit_base.dart';
```
