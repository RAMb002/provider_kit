# change_notifier_kit

[![pub package](https://img.shields.io/pub/v/change_notifier_kit.svg)](https://pub.dev/packages/change_notifier_kit)
[![License: BSD 2-Clause](https://img.shields.io/badge/License-BSD%202--Clause-blue.svg)](https://opensource.org/license/bsd-2-clause/)

**change_notifier_kit** is a Flutter toolkit built on `ChangeNotifier`. It provides notifiers for plain and asynchronous state, owned resources such as debouncers and mutations, and an app-wide observer. Every notifier is a `ChangeNotifier`, so it works with `provider` and `ListenableBuilder`, and a `StateSource`, so it works with every widget of [state_widgets](https://pub.dev/packages/state_widgets).

## ✨ Features

- **State Notifiers** — Hold a value with `StateNotifier` or a lightweight `StateField`.
- **Async Notifiers** — Load data with `FutureNotifier` and `StreamNotifier`, with refresh, rebuild, retry, and protection from outdated results.
- **Reusable Mixins** — Write a mixin once on `AsyncNotifier` and use it with both async notifiers.
- **Owned Resources** — Create fields, mutations, debouncers, and throttlers that are disposed with their owner.
- **Observability** — Report the creation, changes, errors, and disposal of every notifier and mutation to one `StateObserver`.
- **Everything Included** — Re-exports [async_state](https://pub.dev/packages/async_state), [mutations](https://pub.dev/packages/mutations), [state_widgets](https://pub.dev/packages/state_widgets), and [rate_kit](https://pub.dev/packages/rate_kit): one import gives you all of them.

## 📚 Contents

- [Getting started](#-getting-started)
- [StateNotifier](#statenotifier)
- [StateField](#statefield)
- [AsyncStateNotifier](#asyncstatenotifier)
- [FutureNotifier and StreamNotifier](#futurenotifier-and-streamnotifier)
  - [Refresh, rebuild, and invalidate](#refresh-rebuild-and-invalidate)
  - [Setting the state](#setting-the-state)
  - [Outdated work](#outdated-work)
  - [Error handling](#error-handling)
  - [Mixins on AsyncNotifier](#mixins-on-asyncnotifier)
  - [Showing the previous data](#showing-the-previous-data)
- [Resources](#resources)
  - [One state with an async part](#one-state-with-an-async-part)
- [Recipes](#recipes)
- [Configuration](#configuration)
- [Observing notifiers](#observing-notifiers)
- [Custom notifiers](#custom-notifiers)
- [Testing](#testing)

---

## 🚀 Getting started

Add it to your `pubspec.yaml`:

```yaml
dependencies:
  change_notifier_kit: ^0.1.0
```

```dart
import 'package:change_notifier_kit/change_notifier_kit.dart';
```

## StateNotifier

A `StateNotifier` holds one value. Extend it and set the state through its protected `state` setter. Listeners are notified only when the new state differs from the current one.

```dart
class CounterNotifier extends StateNotifier<int> {
  CounterNotifier() : super(0);

  void increment() => state++;
}
```

Show it with any state widget:

```dart
StateBuilder(
  source: counterNotifier,
  builder: (context, count, child) => Text('$count'),
);
```

## StateField

A `StateField` is a lightweight value you can set from outside, such as a form input or a filter. It works with every state widget:

```dart
final StateField<String> query = StateField<String>('');

query.state = 'shoes';
```

Dispose a field you create yourself, or create it with [`stateField`](#resources) to have it disposed with its owner.

## AsyncStateNotifier

An `AsyncStateNotifier` holds an `AsyncState` that you set yourself:

```dart
class ProfileNotifier extends AsyncStateNotifier<Profile> {
  ProfileNotifier(this.repository) : super(const AsyncInitial());

  final ProfileRepository repository;

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      state = AsyncData(await repository.fetchProfile());
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }
}
```

`data` reads the data of an `AsyncData` state, and `dataOrNull` reads it or returns `null`.

## FutureNotifier and StreamNotifier

`FutureNotifier` and `StreamNotifier` load their own `AsyncState`. Override `build` to return the data:

```dart
class ProductsNotifier extends FutureNotifier<List<Product>> {
  ProductsNotifier(this.repository);

  final ProductRepository repository;

  @override
  Future<List<Product>> build() => repository.fetchProducts();
}

class MessagesNotifier extends StreamNotifier<List<Message>> {
  MessagesNotifier(this.chat);

  final ChatRepository chat;

  @override
  Stream<List<Message>> build() => chat.watchMessages();
}
```

Show them with the async state widgets. The data builder is the only required builder:

```dart
AsyncStateBuilder(
  source: productsNotifier,
  dataBuilder: (context, products, child) => ProductList(products),
);
```

A notifier starts in `AsyncLoading` and runs its first build in a microtask. The constructor options change that:

| Option | Effect |
| --- | --- |
| `initialState` | The state before the first build ends, such as cached data. Data and a custom loading state are kept while the first build runs. |
| `startInitialBuild` | `false` starts in `AsyncInitial` and waits for `refresh` or `rebuild`. |
| `loadingMessage` | The message of the loading states that builds show. |

`onInitialize` runs once in a microtask after construction, right before the first build. Use it for setup that needs the finished notifier, and call `super.onInitialize()`.

A `StreamNotifier` cancels the previous subscription before each build. When its stream ends, the state stays as it is.

### Refresh, rebuild, and invalidate

| Method | Use it when | Behavior |
| --- | --- | --- |
| `refresh()` | Reloading the same data, such as pull to refresh. | Keeps the current data while loading, and joins a build that is already running. |
| `rebuild()` | An input of the build changed, such as a search query. | Shows loading and replaces the current build, whose result is then ignored. |
| `invalidate()` | Stopping the current build. | Ignores its result and starts no other build. |

```dart
class SearchNotifier extends FutureNotifier<List<Product>> {
  SearchNotifier(this.repository);

  final ProductRepository repository;
  String _query = '';

  @override
  Future<List<Product>> build() => repository.search(_query);

  void search(String query) {
    _query = query;
    rebuild();
  }
}
```

`refresh` and `rebuild` return a future that completes with the latest build, and fails with its error.

### Setting the state

Inside the notifier, set the state with `state =` or with these helpers:

| Helper | State |
| --- | --- |
| `setInitial()` | `AsyncInitial` |
| `setLoading({message, progress})` | `AsyncLoading`, with `loadingMessage` by default |
| `setData(data)` | `AsyncData` |
| `setError(error, stackTrace)` | `AsyncError` that retries with `refresh`, and reports the error to `onError` and the observer |

A state set by an outdated build is ignored, so a slow response never overwrites a newer one.

### Outdated work

Inside `build`, `whenOutdated` completes once the build is replaced, invalidated, or disposed. Use it to cancel requests:

```dart
@override
Future<List<Product>> build() async {
  final CancelToken cancelToken = CancelToken();
  whenOutdated.then((_) => cancelToken.cancel());
  return repository.search(_query, cancelToken: cancelToken);
}
```

Outside `build`, capture a `token()` and check it after each await:

```dart
Future<void> loadMore() async {
  final AsyncTaskToken token = this.token();
  final List<Product> next = await repository.fetchNextPage();
  if (token.isOutdated) return;
  setData([...data, ...next]);
}
```

### Error handling

A failed build becomes an `AsyncError` with a retry when there is no data and no error yet. Otherwise the notifier keeps its current state, so a failed refresh doesn't hide the data on screen.

- The `onError` hook runs for a failure that became the error state, and for `setError`.
- The observer receives every failure, including those that kept the data.
- An `AsyncError` you set with `state =` reaches neither.

```dart
@override
void onError(Object error, StackTrace stackTrace) {
  super.onError(error, stackTrace);
  analytics.logError(error);
}
```

The error widgets of state_widgets show a Retry button that calls the error's retry callback.

### Mixins on AsyncNotifier

`AsyncNotifier` is the shared base of `FutureNotifier` and `StreamNotifier`. A mixin on it works with both, for example to refresh every failed notifier when the device is back online:

```dart
mixin RefreshWhenOnline<T> on AsyncNotifier<T> {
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

class ProductsNotifier extends FutureNotifier<List<Product>>
    with RefreshWhenOnline<List<Product>> {
  // ...
}
```

`AsyncNotifier` implements `AsyncOperations`, so code that only reloads a notifier can depend on that interface.

### Showing the previous data

`rebuild` shows loading. To keep showing the previous data while it loads, add `ExAsyncStateCacheMixin`. It remembers the last state of each kind that the notifier left:

```dart
class SearchNotifier extends FutureNotifier<List<Product>>
    with ExAsyncStateCacheMixin<List<Product>> {
  // ...
}

AsyncStateBuilder(
  source: searchNotifier,
  loadingBuilder: (context, details) {
    final List<Product>? previous = searchNotifier.exDataStateObject;
    return previous == null
        ? const Center(child: CircularProgressIndicator())
        : ProductList(previous, isUpdating: true);
  },
  dataBuilder: (context, products, child) => ProductList(products),
);
```

`exInitialState`, `exLoadingState`, `exDataState`, and `exErrorState` hold the last state of each kind. `clearCache()` forgets them, and so does disposal.

## Resources

`NotifierResourcesMixin` creates resources that are disposed with their `ChangeNotifier`. Declare them with `late final`, except tasks: see [One state with an async part](#one-state-with-an-async-part):

```dart
class SearchNotifier extends ChangeNotifier with NotifierResourcesMixin {
  late final StateField<String> query = stateField('');
  late final Mutation<void> save = mutation();
  late final MutationGroup<void> deletes = mutationGroup();
  late final Debounce searchDebounce = debounce();
  late final Throttle submitThrottle = throttle();

  void onQueryChanged(String value) {
    debounceRun(() => query.state = value);
  }
}
```

`debounceRun` and `throttleRun` use a shared debouncer and throttler, for when you don't need your own.

To dispose something you create yourself with its owner, call `disposeWith(this)` on it. It works on tasks, such as a `FutureTask` with [lifecycle mixins](https://pub.dev/packages/async_state#lifecycle-mixins), on every `ChangeNotifier`, including Flutter's controllers, and on stream subscriptions and timers:

```dart
class SearchPageState extends State<SearchPage>
    with StateResourcesMixin<SearchPage> {
  late final TextEditingController query =
      TextEditingController().disposeWith(this);
  late final ScrollController scroll = ScrollController().disposeWith(this);
}
```

- `ResourceNotifier` is a `ChangeNotifier` with the mixin already applied.
- `StateResourcesMixin` does the same for a `State` of a `StatefulWidget`, and disposes the resources with it.

See [mutations](https://pub.dev/packages/mutations) for `Mutation` and `MutationGroup`, and [rate_kit](https://pub.dev/packages/rate_kit) for `Debounce` and `Throttle`.

### One state with an async part

A `FutureNotifier`'s whole state is an `AsyncState`. When a screen keeps one state with other values that exist even while loading, such as filters, make the async part one of its fields, and load it with `futureTask` or `streamTask`:

```dart
typedef ProductFilters = ({String query, Category? category});

typedef ProductsState = ({
  ProductFilters filters,
  AsyncState<List<Product>> products,
});

class ProductsNotifier extends StateNotifier<ProductsState>
    with NotifierResourcesMixin {
  ProductsNotifier(this.repository)
    : super((filters: (query: '', category: null), products: AsyncLoading())) {
    _products = futureTask(
      build: repository.fetchProducts,
      getState: () => state.products,
      setState: (products) =>
          state = (filters: state.filters, products: products),
    );
  }

  final ProductRepository repository;

  late final FutureTask<List<Product>> _products;

  /// Lets views reload the products, without publishing or disposing.
  AsyncOperations get productsTask => _products;

  void setFilters(ProductFilters filters) {
    state = (filters: filters, products: state.products);
  }
}
```

The task takes the same options as the `FutureTask` and `StreamTask` constructors, and is disposed with the notifier. It starts its first build when it's created, so create it in the constructor, or in `initState` with `StateResourcesMixin`, rather than in a `late final` initializer, which runs only on first use.

Show the async part with `AsyncStateView`. Parts that only need one field can select it with `StateBuilder.select`, so the filter bar doesn't rebuild while the products load:

```dart
Column(
  children: [
    StateBuilder.select(
      source: productsNotifier,
      selector: (state) => state.filters,
      builder: (context, filters, child) =>
          FilterBar(filters: filters, onChanged: productsNotifier.setFilters),
    ),
    Expanded(
      child: StateBuilder(
        source: productsNotifier,
        builder: (context, state, child) => AsyncStateView(
          state: state.products,
          operations: productsNotifier.productsTask,
          dataBuilder: (context, products, child) =>
              ProductList(filterProducts(products, state.filters)),
        ),
      ),
    ),
  ],
);
```

## Recipes

Patterns for common screens, such as pagination and optimistic updates, are in [Recipes](doc/recipes.md).

## Configuration

Configuration is optional. When needed, call `ChangeNotifierKit.configure` once at startup:

```dart
void main() {
  ChangeNotifierKit.configure(
    observer: const DebugNotifierObserver(),
    mutationConcurrency: MutationConcurrency.ignoreIfBusy,
    errorInfoMapper: (error, stackTrace) {
      if (error is AuthException) {
        return ErrorInfo(message: error.message, code: error.code);
      }
      return ErrorInfo(message: error.toString());
    },
  );

  runApp(const MyApp());
}
```

| Option | Applies to |
| --- | --- |
| `errorInfoMapper` | The `ErrorInfo` of every `AsyncError` and `MutationError`. Without it, the message is `error.toString()`. |
| `observer` | Every notifier and mutation. |
| `mutationConcurrency` | Mutations that don't set their own policy. Defaults to `parallel`. |

It also configures async_state and mutations, so don't call `configureAsyncState` or `configureMutations` yourself. It throws a `StateError` when called twice.

## Observing notifiers

`DebugNotifierObserver` prints every event. For your own logging or analytics, extend `StateObserver`:

```dart
class AnalyticsObserver extends StateObserver {
  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    analytics.log('${source.runtimeType}: ${change.previous} → ${change.next}');
  }

  @override
  void onError(StateSource<Object?> source, Object error, StackTrace stackTrace) {
    super.onError(source, error, stackTrace);
    crashReporter.record(error, stackTrace);
  }
}
```

A notifier can also override `onChange`, which runs before its state changes, and `onError`. An exception thrown by a hook or the observer is reported to `FlutterError.onError` and never stops the state update.

## Custom notifiers

To build a notifier of your own with the same observer reporting and hooks, extend `NotifierBase` from the base library:

```dart
import 'package:change_notifier_kit/change_notifier_kit_base.dart';
```

## Testing

`ChangeNotifierKit.configure` can only be called once. If your tests configure it, reset it after each test:

```dart
tearDown(ChangeNotifierKit.resetForTesting);
```

This also resets async_state and mutations.

---

### 🛠 Features & Bug Reports

Have a feature request or found a bug? Open an issue in the
[GitHub Issue Tracker](https://github.com/RAMb002/provider_kit/issues).

### 🤝 Contributing

Contributions are welcome. You can open an issue or submit a pull request to
fix bugs, add features, or improve the documentation.

Please make sure your changes are tested and follow the existing project
conventions.
