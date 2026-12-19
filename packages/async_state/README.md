# async_state

**async_state** is a pure Dart package for loading asynchronous data into your application state. It provides a sealed `AsyncState<T>` model and two tasks, `FutureTask` and `StreamTask`, that run your futures and streams, publish the matching states, and protect you from outdated results. Tasks don't hold or observe state themselves, so they work with any state holder: a plain Dart class, a Flutter `ChangeNotifier`, or any state-management package.

## Features

- **Structured Async States** — Initial, loading, data, and error states with `when`, `map`, and exhaustive `switch` support.
- **Future and Stream Tasks** — Load a single result with `FutureTask` or follow continuous updates with `StreamTask`.
- **Async Safety** — Results, events, and states from outdated builds are ignored automatically.
- **Refresh, Rebuild, and Invalidate** — Keep data visible while refreshing, reload when inputs change, or stop current work.
- **Cached Data** — Publish cached data while fresh data loads, protected against outdated builds.
- **Error Mapping** — Centralize user-facing error information with a single global mapper.
- **Reusable Tasks** — Extend a task once and reuse it across features.
- **Framework Independent** — Pure Dart, works in Dart and Flutter, with or without a state-management package.

## Contents

- [Getting started](#getting-started)
- [AsyncState](#asyncstate)
  - [Handling AsyncState](#handling-asyncstate)
- [Tasks](#tasks)
  - [FutureTask](#futuretask)
  - [StreamTask](#streamtask)
- [Shared Task Features](#shared-task-features)
  - [Constructor options](#constructor-options)
  - [Refresh and rebuild](#refresh-and-rebuild)
  - [Invalidate the current build](#invalidate-the-current-build)
  - [Publishing states](#publishing-states)
  - [Reusable tasks](#reusable-tasks)
  - [Error handling](#error-handling)
  - [Disposal](#disposal)
- [AsyncTask](#asynctask)

---

## Getting started

#### Add it to your `pubspec.yaml` file

```yaml
dependencies:
  async_state: ^0.1.0
```

```dart
import 'package:async_state/async_state.dart';
```

## AsyncState

`AsyncState<T>` represents the different states of asynchronous data:

- `AsyncInitial` — no work has been requested yet.
- `AsyncLoading` — work is in progress, with an optional `message` and `progress`.
- `AsyncData<T>` — the latest successful value.
- `AsyncError` — the latest failure, with the original `error`, its `stackTrace`, user-facing `errorInfo`, and an optional `onRetry` callback.

States are immutable and compare by value. `AsyncState<T>` also provides `data` and `dataOrNull` getters, and `isInitial`, `isLoading`, `isData`, and `isError` checks.

An empty result is still a successful result: an empty list is represented as `AsyncData<List<Product>>([])`, and how to present it is up to your application.

### Handling AsyncState

`AsyncState<T>` is sealed, so a `switch` handles every state:

```dart
final text = switch (state) {
  AsyncInitial() => 'Nothing loaded yet',
  AsyncLoading(:final message) => message ?? 'Loading...',
  AsyncData(:final data) => '${data.length} products',
  AsyncError(:final errorInfo) => errorInfo.message,
};
```

It also provides `when()`, `maybeWhen()`, `whenOrNull()`, `map()`, `maybeMap()`, and `mapOrNull()`:

```dart
state.when(
  initialState: () => ...,
  loadingState: (message, progress) => ...,
  dataState: (data) => ...,
  errorState: (errorInfo, error, stackTrace, onRetry) => ...,
);
```

Use `map()` when you need to handle the concrete state objects instead. The `maybe` and `OrNull` variants let you handle only the states you need.

## Tasks

A task runs your asynchronous work and publishes the resulting states. It never stores the state: the object that owns the state, called the owner, keeps it and passes the task two callbacks:

- `getState` — reads the owner's current state.
- `setState` — publishes a new state through the owner.

Tasks are designed for owners whose whole state is one `AsyncState<T>`. Inputs such as identifiers, queries, and filters are parameters or fields of the owner, not part of its state.

### FutureTask

`FutureTask<T>` loads a single result through a `Future`. Provide `build`, and the task publishes `AsyncLoading`, then `AsyncData` or `AsyncError`.

```dart
final productsTask = FutureTask<List<Product>>(
  build: repository.fetchProducts,
  getState: () => state,
  setState: (next) => state = next,
);

await productsTask.refresh();

productsTask.dispose();
```

`state` is wherever your state lives: a class field, a widget's state, or a state holder. The task starts its first build automatically, right after construction, so start the state at `AsyncLoading`.

### StreamTask

`StreamTask<T>` follows continuous updates through a `Stream`. Provide `build`, and the task manages the subscription and publishes each event as `AsyncData`.

```dart
final messagesTask = StreamTask<List<Message>>(
  build: () => repository.watchMessages(roomId: roomId),
  getState: () => state,
  setState: (next) => state = next,
);

await messagesTask.refresh();

messagesTask.dispose();
```

Stream errors are handled like build failures, and later data recovers from an error. When the stream completes, the current state is kept.

## Shared Task Features

Both `FutureTask` and `StreamTask` share the following features.

### Constructor options

`build` · `getState` · `setState` · `onError` (default: `null`) · `loadingMessage` (default: `null`) · `startInitialBuild` (default: `true`).

Set `startInitialBuild` to `false` to start manually using `refresh()` or `rebuild()`, and start the owner at `AsyncInitial`.

### Refresh and rebuild

Use `refresh()` to rerun `build` with the same inputs. Use `rebuild()` when an input that determines the result changes, such as a search query or filter.

When the current state is `AsyncData`, `refresh()` keeps the existing data visible while loading. The new result replaces it when available, and if the refresh fails, the existing data is preserved. `rebuild()` always publishes `AsyncLoading`, because the old data belongs to the old inputs.

```dart
var query = '';

final productsTask = FutureTask<List<Product>>(
  build: () => repository.fetchProducts(query: query),
  getState: () => state,
  setState: (next) => state = next,
);

void search(String value) {
  query = value;
  productsTask.rebuild();
}
```

Both return a future that completes when the latest relevant build finishes, and fails with its original error and stack trace. You can also ignore it.

### Invalidate the current build

Use `invalidate()` to stop the current build without starting a replacement or changing the current state. A `StreamTask` also cancels its subscription.

```dart
productsTask.invalidate();
```

> **Outdated builds:** Tasks automatically protect against outdated builds. When `refresh()` or `rebuild()` starts a new build, later results, events, and states from the previous build are ignored. This prevents older builds from overwriting newer state.

For asynchronous work outside `build`, use `checkStaleness()` to ensure its result is still relevant before applying it.

For example, `loadNextPage()` may still be running when `rebuild()` starts a new build. If the page request completes afterward, its result is stale and must not be appended to the current `AsyncData`.

```dart
Future<void> loadNextPage() async {
  final isStale = productsTask.checkStaleness();

  final products = await repository.fetchNextPage();

  if (isStale()) return;

  state = AsyncData([...state.data, ...products]);
}
```

The captured check returns `true` after a refresh, rebuild, invalidation, or disposal. It does not cancel the underlying asynchronous work.

### Publishing states

Use `publish()` to publish a state through the owner. Inside `build`, a published state is ignored once that build is outdated. This makes it the right way to show cached data while fresh data loads:

```dart
productsTask = FutureTask(
  build: () async {
    final cached = await cache.readProducts();

    if (cached != null) productsTask.publish(AsyncData(cached));

    return repository.fetchProducts();
  },
  getState: () => state,
  setState: (next) => state = next,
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

The first build starts after the constructor completes, so `build()` can use the task's fields. Inside an overridden `build()`, call `publish()` directly.

To show `AsyncLoading` instead of keeping data during a refresh, override `refresh()`:

```dart
@override
Future<void> refresh() {
  publish(const AsyncLoading());
  return super.refresh();
}
```

### Error handling

When a build fails, the task publishes an `AsyncError` whose `onRetry` calls `refresh()`. If data is still shown, for example during a refresh, the data is kept instead.

Besides the original error and stack trace, `AsyncError` contains an `ErrorInfo` object with user-facing error details, such as a message and error code. This allows your UI to display a meaningful error through `errorInfo.message` without needing to understand individual exception types.

`ErrorInfoMapper` converts the original error and stack trace into `ErrorInfo`. Configure it once at application startup:

```dart
void main() {
  configureAsyncState(
    errorInfoMapper: (error, stackTrace) {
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
onError: (error, stackTrace) => logger.error('Products failed', error, stackTrace),
```

Use `onError` for side effects only, such as logging. To control the state a failure produces, catch the error inside `build`, `publish()` an `AsyncError`, and rethrow.

### Disposal

Call `dispose()` when the owner is disposed. Outdated work can still finish later; disposal ensures its results never reach an owner that no longer exists, and cancels a `StreamTask`'s subscription.

## AsyncTask

`AsyncTask<T>` is the common interface of `FutureTask` and `StreamTask`. Use it as a type for code that works with any task:

```dart
Future<void> refreshAll(Iterable<AsyncTask<Object?>> tasks) {
  return Future.wait(tasks.map((task) => task.refresh()));
}
```

Extend `FutureTask` or `StreamTask` to create your own tasks. Implement `AsyncTask` directly only for types that must be usable wherever a task is accepted, such as test doubles.

---

### 🛠 Features & Bug Reports
Have a feature request or found a bug? Open an issue in the
[GitHub Issue Tracker](https://github.com/RAMb002/provider_kit/issues).

### 🤝 Contributing

Contributions are welcome. You can open an issue or submit a pull request to
fix bugs, add features, or improve the documentation.

Please make sure your changes are tested and follow the existing project
conventions.
