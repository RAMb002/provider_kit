# async_state

[![pub package](https://img.shields.io/pub/v/async_state.svg)](https://pub.dev/packages/async_state)
[![License: BSD 2-Clause](https://img.shields.io/badge/License-BSD%202--Clause-blue.svg)](https://opensource.org/license/bsd-2-clause/)

**async_state** is a pure Dart package for loading asynchronous data into your application state. It provides a sealed `AsyncState<T>` model and two tasks, `FutureTask` and `StreamTask`, that run your futures and streams, publish the matching states, and protect you from outdated results. Tasks do not hold or observe state themselves, so they work with any state holder: a plain Dart class, a Flutter `ChangeNotifier`, or any state-management package.

## Features

- **Structured Async States** — Initial, loading, data, and error states with `when`, `map`, and exhaustive `switch` support.
- **Future and Stream Tasks** — Load a single result with `FutureTask` or follow continuous updates with `StreamTask`.
- **Async Safety** — Results, events, and states from outdated builds are ignored automatically.
- **Cancellation** — Stop outdated work, such as a network request, the moment a newer build replaces it.
- **Refresh, Invalidate, and Rebuild** — Refresh visible data, load it again after a change, or reload for new inputs.
- **Pause and Resume** — Stop a task, such as a stream, and start it again later.
- **Cached Data** — Publish cached data while fresh data loads, protected against outdated builds.
- **Derived States** — Filter, sort, or convert the data of a state without storing a second copy.
- **Combined States** — Combine several states into one, with a single loading state, error, and retry.
- **Combined Operations** — Refresh, invalidate, or rebuild several tasks at once.
- **Error Mapping** — Centralize user-facing error information with a single global mapper.
- **Reusable Tasks** — Extend a task once and reuse it across features.
- **Framework Independent** — Pure Dart, works in Dart and Flutter, with or without a state-management package.

## Contents

- [Getting started](#getting-started)
- [AsyncState](#asyncstate)
  - [Handling AsyncState](#handling-asyncstate)
  - [Deriving a state](#deriving-a-state)
  - [Combining states](#combining-states)
- [Tasks](#tasks)
  - [FutureTask](#futuretask)
  - [StreamTask](#streamtask)
- [Shared Task Features](#shared-task-features)
  - [Constructor options](#constructor-options)
  - [Start the first build](#start-the-first-build)
  - [Refresh, invalidate, and rebuild](#refresh-invalidate-and-rebuild)
  - [Stop and start again](#stop-and-start-again)
  - [Wait for the data](#wait-for-the-data)
  - [Outdated work](#outdated-work)
  - [Publishing states](#publishing-states)
  - [Reusable tasks](#reusable-tasks)
  - [Lifecycle mixins](#lifecycle-mixins)
  - [Error handling](#error-handling)
  - [Disposal](#disposal)
- [AsyncTask](#asynctask)
  - [AsyncOperations](#asyncoperations)
- [Testing](#testing)

---

## Getting started

Add it to your `pubspec.yaml`:

```yaml
dependencies:
  async_state: ^0.1.0
```

```dart
import 'package:async_state/async_state.dart';
```

Runnable examples for every feature are in the [example](example/) folder.

## AsyncState

<!-- #region async-state -->

`AsyncState<T>` represents the different states of asynchronous data:

- `AsyncInitial` — no work has been requested yet.
- `AsyncLoading` — work is in progress, with an optional `message` and `progress`.
- `AsyncData<T>` — the latest successful value.
- `AsyncError` — the latest failure, with the original `error`, its `stackTrace`, user-facing `errorInfo`, and an optional `onRetry` callback.

States are immutable and compare by value. `AsyncState<T>` also provides `data` and `dataOrNull` getters, and `isInitial`, `isLoading`, `isData`, and `isError` checks.

<!-- #endregion -->

### Handling AsyncState

Use `when()` to handle every state:

```dart
final String text = state.when(
  initialState: () => 'Nothing loaded yet',
  loadingState: (String? message, double? progress) => message ?? 'Loading...',
  dataState: (List<Product> products) => '${products.length} products',
  errorState: (
    ErrorInfo errorInfo,
    Object error,
    StackTrace stackTrace,
    RetryCallback? onRetry,
  ) =>
      errorInfo.message,
);
```

Use `maybeWhen()` to handle only the states you need. `orElse` handles the rest, for example the initial and loading states together:

```dart
final String text = state.maybeWhen(
  dataState: (List<Product> products) => '${products.length} products',
  orElse: () => 'Loading...',
);
```

Use `whenOrNull()` when the other states need no result:

```dart
final int? count = state.whenOrNull(
  dataState: (List<Product> products) => products.length,
);
```

`map()`, `maybeMap()`, and `mapOrNull()` work the same way, but receive the complete state objects instead of their values.

### Deriving a state

Use `mapData()` to derive a state from another one, such as a filtered list:

```dart
AsyncState<List<Product>> get inStockState => productsState.mapData(
  (List<Product> products) =>
      products.where((Product product) => product.inStock).toList(),
);
```

Only the data is transformed. Initial, loading, and error states are kept as they are, so the derived state loads and fails together with the original. If the transform throws, the derived state is an `AsyncError`.

The original state is never changed. Keep the full data in your state, keep filter inputs such as a search query next to it, and derive what to show whenever you read it. There is no second copy to keep in sync, and refreshed data is filtered automatically.

### Combining states

Use `combine()` to handle several states as one, for example the states of several tasks shown on the same screen:

```dart
final AsyncState<(List<Movie>, Profile)> dashboard =
    (moviesState, profileState).combine();

dashboard.maybeWhen(
  dataState: ((List<Movie>, Profile) data) {
    final (List<Movie> movies, Profile profile) = data;
    showDashboard(movies, profile);
  },
  errorState: (
    ErrorInfo errorInfo,
    Object error,
    StackTrace stackTrace,
    RetryCallback? onRetry,
  ) =>
      showError(errorInfo.message, onRetry: onRetry),
  orElse: showLoading,
);
```

The data of the combined state is a record of their data, in order. `orElse` shows the loading view for both the initial and loading states.

The combined state is the first of these that applies:

1. `AsyncError` when any state is an error. It shows the first error, and its `onRetry` retries every failed state.
2. `AsyncInitial` when any state is initial.
3. `AsyncLoading` when any state is loading, with the first message and the average progress.
4. `AsyncData` when every state has data.

Use `combineInto()` to combine the data into your own type. It is called only when every state has data:

```dart
final AsyncState<Dashboard> dashboard =
    (moviesState, profileState).combineInto(Dashboard.new);

dashboard.maybeWhen(
  dataState: (Dashboard dashboard) =>
      showDashboard(dashboard.movies, dashboard.profile),
  orElse: showLoading,
);
```

Records of two to ten states can be combined. To combine any number of states of the same type, use a list:

```dart
final AsyncState<List<User>> members = memberStates.combine();
```

Combining stores nothing and listens to nothing, so combine again whenever the states change, for example in a getter.

## Tasks

A task runs your asynchronous work and publishes the resulting states. It never stores the state: the object that owns the state, called the owner, keeps it and passes the task two callbacks:

- `getState` — reads the owner's current state.
- `setState` — publishes a new state through the owner.

The state can live anywhere: a class field, a widget's state, or a property of a larger state object. The task only reads and writes that one `AsyncState<T>`.

### FutureTask

`FutureTask<T>` loads a single result through a `Future`. Provide `build`, and the task publishes `AsyncLoading`, then `AsyncData` or `AsyncError`.

```dart
class ProductsController {
  ProductsController(this.repository) {
    productsTask.startBuild();
  }

  final ProductRepository repository;

  AsyncState<List<Product>> state = const AsyncLoading<List<Product>>();

  late final FutureTask<List<Product>> productsTask = FutureTask<List<Product>>(
    build: repository.fetchProducts,
    getState: () => state,
    setState: (AsyncState<List<Product>> next) => state = next,
  );

  void dispose() => productsTask.dispose();
}
```

The field is `late` because its initializer uses other members of the class. Creating the task loads nothing; `startBuild()` starts the first build.

### StreamTask

`StreamTask<T>` follows continuous updates through a `Stream`. Provide `build`, and the task manages the subscription and publishes each event as `AsyncData`.

```dart
final StreamTask<List<Message>> messagesTask = StreamTask<List<Message>>(
  build: () => repository.watchMessages(roomId: roomId),
  getState: () => state,
  setState: (AsyncState<List<Message>> next) => state = next,
);

messagesTask.startBuild();
```

Stream errors are handled like build failures, and later data recovers from an error. When the stream completes, the current state is kept.

## Shared Task Features

Both `FutureTask` and `StreamTask` share the following features.

### Constructor options

`build` · `getState` · `setState` · `onError` (default: `null`) · `loadingMessage` (default: `null`).

### Start the first build

Call `startBuild()` where the state is created, such as in the constructor of its class or in the `initState` of a widget, to load the data right away:

- The build starts once the constructor has completed, so `build` can use every field.
- Once a build has started, `startBuild()` does nothing, even when that build failed. Use `refresh()` to load again.

Without `startBuild()`, the first call to `refresh()`, `rebuild()`, or `ensureLoaded()` starts the first build. Start the state at `AsyncLoading` when you call `startBuild()` right away, and at `AsyncInitial` otherwise.

### Refresh, invalidate, and rebuild

Three methods run `build` again:

| Method | Use it | Existing data | A running build |
| --- | --- | --- | --- |
| `refresh()` | To load the same data again, such as for pull to refresh | Stays visible | Is joined |
| `invalidate()` | After a change, such as saving an item | Stays visible | Is replaced |
| `rebuild()` | When an input changes, such as a search query | Is replaced by `AsyncLoading` | Is replaced |

Existing data stays visible until the new result replaces it, and is preserved if the new build fails. Without data, for example after an error, every method publishes `AsyncLoading`.

`invalidate()` marks the data as out of date and loads it again. A `refresh()` would join a running build, which may have read the data before the change:

```dart
Future<void> addProduct(Product product) async {
  await repository.addProduct(product);
  await productsTask.invalidate();
}
```

Before the first build, `invalidate()` loads nothing, because that build reads the changed data anyway.

`rebuild()` clears the data, because it belongs to the old inputs:

```dart
String query = '';

final FutureTask<List<Product>> productsTask = FutureTask<List<Product>>(
  build: () => repository.fetchProducts(query: query),
  getState: () => state,
  setState: (AsyncState<List<Product>> next) => state = next,
);

void search(String value) {
  query = value;
  productsTask.rebuild();
}
```

Several `invalidate()` and `rebuild()` calls made before the next build starts run a single build with the latest inputs.

Every method returns a future that completes when the latest relevant build finishes, and fails with its original error and stack trace. You can also ignore it.

### Stop and start again

Use `stopBuild()` to stop the current build without starting a replacement or changing the current state. A `StreamTask` also cancels its subscription. `startBuild()` then starts loading again and keeps the existing data visible, so together they pause and resume a stream:

```dart
void onPause() => messagesTask.stopBuild();

void onResume() => messagesTask.startBuild();
```

While a task is stopped, `invalidate()` loads nothing, because the next build reads the changed data anyway.

### Wait for the data

Use `ensureLoaded()` when a method needs a task's data. It returns the data, waits for it while it loads, or loads it first, and fails with the error if that load fails:

```dart
Future<void> checkout() async {
  final Cart cart = await cartTask.ensureLoaded();
  await repository.placeOrder(cart);
}
```

When one load needs the result of another, prefer a single task that awaits both in its `build`.

### Outdated work

A build becomes outdated when `invalidate()` or `rebuild()` replaces it, or `stopBuild()` or `dispose()` stops it. Its later results, events, and published states are ignored automatically, so an older build never overwrites newer state.

`refresh()` never makes a build outdated. It joins a running build, because that build's result is still the one that will be published, and it starts a new build only when none is running.

The outdated work itself still runs to the end, though. To stop it, pass `whenOutdated` to work that can be cancelled, such as a network request. It is a `Future<void>` that completes when the running build becomes outdated:

```dart
late final FutureTask<List<Product>> searchTask;

searchTask = FutureTask<List<Product>>(
  build: () => repository.search(query, cancelled: searchTask.whenOutdated),
  getState: () => state,
  setState: (AsyncState<List<Product>> next) => state = next,
);
```

Every keystroke that calls `searchTask.rebuild()` now cancels the previous request.

Only the code that talks to the network needs to know how to cancel. For example, with `dio`:

```dart
extension CancelSignalToDio on Future<void> {
  CancelToken toCancelToken() {
    final CancelToken cancelToken = CancelToken();
    then((void _) => cancelToken.cancel());
    return cancelToken;
  }
}

Future<List<Product>> search(String query, {Future<void>? cancelled}) async {
  final Response<List<Object?>> response = await dio.get<List<Object?>>(
    '/products',
    queryParameters: <String, Object?>{'q': query},
    cancelToken: cancelled?.toCancelToken(),
  );
  return parseProducts(response.data);
}
```

Passing `cancelled` is optional at every level. Without it, outdated results are still ignored; the request just runs to the end.

#### Work outside build

`whenOutdated` is only available inside `build`. For asynchronous work outside `build` that updates the same state, such as loading the next page, capture a `token()` first:

```dart
Future<void> loadNextPage() async {
  final AsyncTaskToken token = productsTask.token();

  final List<Product> products = await repository.fetchNextPage();

  if (token.isOutdated) return;

  state = AsyncData<List<Product>>(<Product>[...state.data, ...products]);
}
```

The token becomes outdated after the next refresh, rebuild, invalidation, or disposal, so a page loaded for old data is not appended to the data that replaces it. A refresh that was already running when you captured the token does not make it outdated. When that can happen, compare the data from before and after the `await` instead. Check `isOutdated` after each `await`. The request itself is not cancelled. It runs to the end, and its result is ignored.

### Publishing states

Use `publish()` to publish a state through the owner. Inside `build`, a published state is ignored once that build is outdated. This makes it the right way to show cached data while fresh data loads:

```dart
late final FutureTask<List<Product>> productsTask;

productsTask = FutureTask<List<Product>>(
  build: () async {
    final List<Product>? cached = await cache.readProducts();

    if (cached != null) productsTask.publish(AsyncData<List<Product>>(cached));

    return repository.fetchProducts();
  },
  getState: () => state,
  setState: (AsyncState<List<Product>> next) => state = next,
);
```

If the remote request fails, the cached data is preserved. Outside `build`, `publish()` publishes directly, like the owner's own setter.

### Reusable tasks

Extend `FutureTask` or `StreamTask` and override `build()` to reuse a task across features. Pass its inputs as constructor parameters:

```dart
class ProductsTask extends FutureTask<List<Product>> {
  ProductsTask({
    required this.repository,
    required this.categoryId,
    required super.getState,
    required super.setState,
  });

  final ProductRepository repository;
  final String categoryId;

  @override
  Future<List<Product>> build() {
    return repository.fetchProducts(categoryId: categoryId);
  }
}
```

Inside an overridden `build()`, call `publish()` and `whenOutdated` directly.

To show `AsyncLoading` instead of keeping data during a refresh, override `refresh()`:

```dart
@override
Future<void> refresh() {
  publish(const AsyncLoading<List<Product>>());
  return super.refresh();
}
```

### Lifecycle mixins

To add a feature to any task, write a mixin on `AsyncTask`. `onInitialize()` runs once, right before the first build, and `dispose()` runs when the task is disposed. `state` reads the owner's state:

```dart
mixin RefreshWhenOnline<T> on AsyncTask<T> {
  StreamSubscription<bool>? _subscription;

  @override
  void onInitialize() {
    super.onInitialize();
    _subscription = connectivity.onlineChanges.listen((isOnline) {
      if (isOnline && state.isError) refresh();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class OnlineFutureTask<T> = FutureTask<T> with RefreshWhenOnline<T>;
```

Always call `super`. A task disposed before its first microtask never runs `onInitialize()`, so `dispose()` must also work without it.

### Error handling

When a build fails, the task publishes an `AsyncError` whose `onRetry` calls `refresh()`. If data is still shown, for example during a refresh, the data is kept instead. An error that your `setState` throws while data is published is handled the same way.

Besides the original error and stack trace, `AsyncError` contains an `ErrorInfo` object with user-facing error details, such as a message and error code. This allows your UI to display a meaningful error through `errorInfo.message` without needing to understand individual exception types.

`ErrorInfoMapper` converts the original error and stack trace into `ErrorInfo`. Configure it once at application startup:

```dart
void main() {
  configureAsyncState(
    errorInfoMapper: (Object error, StackTrace stackTrace) {
      if (error is AuthException) {
        return const ErrorInfo(
          message: 'Authentication failed.',
          code: 'authentication_failed',
        );
      }

      return ErrorInfo(message: error.toString());
    },
  );

  // Start the application.
}
```

Configuring `ErrorInfoMapper` is optional. If omitted, `error.toString()` is used as the default error message.

Use `onError` to be notified of every failure, including a failed refresh that keeps the data visible:

```dart
onError: (Object error, StackTrace stackTrace) =>
    logger.error('Products failed', error, stackTrace),
```

Use `onError` for side effects only, such as logging. To control the state a failure produces, catch the error inside `build`, `publish()` an `AsyncError`, and rethrow.

### Disposal

Call `dispose()` when the owner is disposed. Outdated work can still finish later; disposal ensures its results never reach an owner that no longer exists, and cancels a `StreamTask`'s subscription.

## AsyncTask

`AsyncTask<T>` is the common interface of `FutureTask` and `StreamTask`. Use it as a type for code that works with any task.

Extend `FutureTask` or `StreamTask` to create your own tasks. Implement `AsyncTask` directly only for types that must be usable wherever a task is accepted, such as test doubles.

### AsyncOperations

`AsyncOperations` is the interface with `startBuild()`, `refresh()`, `invalidate()`, `rebuild()`, and `stopBuild()`, and every task implements it. Expose a task as `AsyncOperations` to let other code load its state without being able to publish states or dispose the task:

```dart
AsyncOperations get products => productsTask;
```

Use `AsyncOperations.combine()` to reload several tasks together, for example every task behind one screen:

```dart
final AsyncOperations dashboard = AsyncOperations.combine(
  <AsyncOperations>[moviesTask, profileTask],
);

await dashboard.refresh();
```

`refresh()`, `invalidate()`, and `rebuild()` run every operation together and complete when all of them finish. If any fail, the first failure in list order is rethrown. `startBuild()` and `stopBuild()` start and stop every operation.

The result is an `AsyncOperations` too, so it can be exposed like a single task. Each owner still disposes its own tasks.

## Testing

Tasks are plain Dart objects, so they can be tested directly. Await `refresh()` to wait for the load:

```dart
test('loads products', () async {
  AsyncState<List<String>> state = const AsyncInitial<List<String>>();

  final FutureTask<List<String>> task = FutureTask<List<String>>(
    build: () async => <String>['Lamp', 'Chair'],
    getState: () => state,
    setState: (AsyncState<List<String>> next) => state = next,
  );
  addTearDown(task.dispose);

  await task.refresh();

  expect(state.data, <String>['Lamp', 'Chair']);
});
```

`configureAsyncState` can only be called once. If your tests configure it, reset it after each test with `tearDown(resetAsyncStateForTesting);`.

---

### 🛠 Features & Bug Reports

Have a feature request or found a bug? Open an issue in the
[GitHub Issue Tracker](https://github.com/RAMb002/provider_kit/issues).

### 🤝 Contributing

Contributions are welcome. You can open an issue or submit a pull request to
fix bugs, add features, or improve the documentation.

Please make sure your changes are tested and follow the existing project
conventions.

### Connect with Me

Stay updated and reach out for collaborations!

**Website:** [Ram Prasanth](https://ramprasanth.web.app/)

[![Buy Me a Coffee](https://www.buymeacoffee.com/assets/img/guidelines/download-assets-sm-3.svg)](https://buymeacoffee.com/ramprasanth)
