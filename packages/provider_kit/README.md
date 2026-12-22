# provider_kit

[![pub package](https://img.shields.io/pub/v/provider_kit.svg)](https://pub.dev/packages/provider_kit)
[![License: BSD 2-Clause](https://img.shields.io/badge/License-BSD%202--Clause-blue.svg)](https://opensource.org/license/bsd-2-clause/)

<p align="center">
  <img src="https://github.com/user-attachments/assets/76d037a7-16b0-4d77-92f0-18fa7d815ba9"
   width="100%"
   alt="ProviderKit"
   style="border-radius: 16px;"
   />
</p>

---

**provider_kit** is a Flutter toolkit for apps that use [provider](https://pub.dev/packages/provider). It provides notifiers for plain and asynchronous state, reactive widgets, mutations, and resources that are disposed with their owner, to help you write less code while keeping your app simple and predictable. Provide your notifiers with provider, and look them up in any widget with `context.source`.

## ✨ Features

- **State Notifiers** — Hold a value with `StateNotifier`, or a lightweight `StateField`.
- **Async Notifiers** — Load data with `FutureNotifier` and `StreamNotifier`, with refresh, rebuild, retry, and protection from outdated results.
- **Reactive Widgets** — Builders, listeners, and consumers for plain and async state, with app-wide default widgets.
- **Provider Lookups** — Find a provided notifier with `context.source`, and follow it when the provider replaces it.
- **Mutations** — Run user actions, such as submitting a form, with their own loading, success, and error states.
- **Owned Resources** — Create fields, tasks, mutations, debouncers, and throttlers that are disposed with their owner.
- **Error Mapping & Observation** — Map errors to user-facing messages once, and observe every notifier and mutation.
- **Built on change_notifier_kit** — Includes all of [change_notifier_kit](https://pub.dev/packages/change_notifier_kit).

## 📚 Contents

- [Getting started](#-getting-started)
- [State](#state)
  - [StateNotifier](#statenotifier)
  - [StateField](#statefield)
  - [State widgets](#state-widgets)
- [Async state](#async-state)
  - [FutureNotifier](#futurenotifier)
  - [StreamNotifier](#streamnotifier)
  - [Refresh and rebuild](#refresh-and-rebuild)
  - [Error handling](#error-handling)
  - [AsyncStateNotifier](#asyncstatenotifier)
  - [Async state widgets](#async-state-widgets)
  - [Default widgets](#default-widgets)
- [Mutations](#mutations)
  - [MutationGroup](#mutationgroup)
- [Resources](#resources)
  - [Debounce and throttle](#debounce-and-throttle)
  - [Disposing your own objects](#disposing-your-own-objects)
  - [One state with an async part](#one-state-with-an-async-part)
- [Configuration](#configuration)
- [Observing notifiers](#observing-notifiers)
- [Testing](#testing)
- [Learn more](#-learn-more)

---

## 🚀 Getting started

Add it to your `pubspec.yaml`, along with provider:

```yaml
dependencies:
  provider_kit: ^0.6.0
  provider: ^6.1.5
```

```dart
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
```

## State

Reusable notifiers and widgets for managing application state and reacting to state changes.

<p>
  <img
    src="https://github.com/user-attachments/assets/e5a1b3d2-6e95-4bcf-aa31-b88a5dd10046"
    width="354"
    height="240"
    alt="State Widgets Demo"
  />
</p>

### StateNotifier

`StateNotifier` holds one value. Extend it and set the state through its protected `state` setter. Listeners are notified only when the new state differs from the current one.

```dart
class CounterNotifier extends StateNotifier<int> {
  CounterNotifier() : super(0);

  void increment() => state++;
}
```

### StateField

`StateField` is a lightweight value you can set from outside, such as a search query or a filter:

```dart
final StateField<String> query = StateField<String>('');

query.state = 'shoes';
```

Dispose it when you no longer need it: `query.dispose()`. Created as a [resource](#resources), shown later, it's disposed for you.

### Providing notifiers

Every notifier is a `ChangeNotifier`, so provide it with `ChangeNotifierProvider`, which also disposes it:

```dart
ChangeNotifierProvider(
  create: (context) => CounterNotifier(),
  child: const CounterPage(),
);
```

In callbacks such as `onPressed`, read it with provider's `context.read`:

```dart
FilledButton(
  onPressed: () => context.read<CounterNotifier>().increment(),
  child: const Text('Add'),
);
```

### State widgets

In the `source` of every state widget, look up the notifier with `context.source<P>()`, not provider's `context.watch` or `context.read`.

Show a notifier with `StateBuilder`:

```dart
StateBuilder(
  source: (context) => context.source<CounterNotifier>(),
  builder: (context, count, child) => Text('$count'),
);
```

Only this widget rebuilds when the count changes.

<!-- #include state_widgets:state-widgets -->

These widgets work with any notifier:

| Widget | Use it to |
| --- | --- |
| [`StateBuilder`](https://pub.dev/packages/state_widgets#statebuilder) | Build from the state, and rebuild when it changes. |
| [`StateListener`](https://pub.dev/packages/state_widgets#statelistener) | Run side effects, such as navigating, without rebuilding. |
| [`StateConsumer`](https://pub.dev/packages/state_widgets#stateconsumer) | Build and run side effects together. |
| [`.select`](https://pub.dev/packages/state_widgets#select-state-widgets) | Do the same with one part of the state. |
| [`.combine`](https://pub.dev/packages/state_widgets#combined-state-widgets) | Do the same with several notifiers. |
| [`WatchBuilder`](https://pub.dev/packages/state_widgets#watchbuilder) | Build from every notifier its builder reads with `.watch`. |

Learn more in [state_widgets › State widgets](https://pub.dev/packages/state_widgets#state-widgets).

<!-- #endinclude -->

### Several notifiers

The `.combine` widgets read several notifiers through `.watch`, a getter on each notifier, not provider's `context.watch`. Look each of them up with `context.source`:

```dart
StateBuilder.combine(
  source: (context) => (
    user: context.source<UserNotifier>().watch,
    cart: context.source<CartNotifier>().watch,
  ),
  builder: (context, state, child) =>
      Text('${state.user.name}: ${state.cart.length} items'),
);
```

`WatchBuilder` works the same way, in its builder.

## Async state

<!-- #include async_state:async-state -->

`AsyncState<T>` represents the different states of asynchronous data:

- `AsyncInitial` — no work has been requested yet.
- `AsyncLoading` — work is in progress, with an optional `message` and `progress`.
- `AsyncData<T>` — the latest successful value.
- `AsyncError` — the latest failure, with the original `error`, its `stackTrace`, user-facing `errorInfo`, and an optional `onRetry` callback.

States are immutable and compare by value. `AsyncState<T>` also provides `data` and `dataOrNull` getters, and `isInitial`, `isLoading`, `isData`, and `isError` checks.

Learn more in [async_state › AsyncState](https://pub.dev/packages/async_state#asyncstate).

<!-- #endinclude -->

### FutureNotifier

`FutureNotifier` loads its state from a `Future`. Override `build()` to return the data, and the notifier publishes the loading, data, and error states:

```dart
class ProductsNotifier extends FutureNotifier<List<Product>> {
  ProductsNotifier(this.repository);

  final ProductRepository repository;

  @override
  Future<List<Product>> build() => repository.fetchProducts();
}
```

### StreamNotifier

`StreamNotifier` loads its state from a `Stream`, and manages the subscription:

```dart
class MessagesNotifier extends StreamNotifier<List<Message>> {
  MessagesNotifier(this.chat);

  final ChatRepository chat;

  @override
  Stream<List<Message>> build() => chat.watchMessages();
}
```

Both start loading right away. Their options: `initialState` (default: `AsyncLoading`) · `startInitialBuild` (default: `true`) · `loadingMessage` (default: `null`).

### Refresh and rebuild

Use `refresh()` to run `build()` again with the same inputs, such as pull to refresh. It keeps the current data on screen while loading.

Use `rebuild()` when an input of the build changes, such as a search query. It shows loading until the new result arrives. To keep the previous results on screen instead, see [Showing the previous data](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md#showing-the-previous-data).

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

> [!NOTE]
> A build replaced by `refresh()` or `rebuild()` can no longer change the state, so a slow response never overwrites a newer one. To cancel its request, see [Outdated work](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md#outdated-work).

Inside the notifier, set the state with `setInitial()` · `setLoading()` · `setData(data)` · `setError(error, stackTrace)`.

### Error handling

A failed build becomes an `AsyncError` with a retry. When the notifier already has data, it keeps it, so a failed refresh doesn't hide what's on screen.

`errorInfo.message` holds the message to show, from the `errorInfoMapper` you [configure](#configuration). To react to errors in the notifier, override `onError`: see [Error handling](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md#error-handling).

### AsyncStateNotifier

`AsyncStateNotifier` holds an `AsyncState` that you set yourself:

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

For common async work, prefer `FutureNotifier` or `StreamNotifier`, which set these states for you.

### Async state widgets

Show an async notifier with `AsyncStateBuilder`:

```dart
AsyncStateBuilder(
  source: (context) => context.source<ProductsNotifier>(),
  dataBuilder: (context, products, child) => ProductList(products),
);
```

<!-- #include state_widgets:async-state-widgets -->

The async widgets take a notifier that holds an `AsyncState`, and show each of its states.

<p>
  <img
    src="https://github.com/user-attachments/assets/0a8736e6-56c3-4c8d-9774-5a67a9954396"
    width="325.5"
    height="262.5"
    alt="Async State Widgets Demo"
  />
</p>

Each state has a builder and a listener:

| State | Builder | Listener | App-wide default |
| --- | --- | --- | :---: |
| `AsyncInitial` | `initialBuilder` | `onInitial` | ✅ |
| `AsyncLoading` | `loadingBuilder` | `onLoading` | ✅ |
| `AsyncError` | `errorBuilder` | `onError` | ✅ |
| `AsyncData` | `dataBuilder` | `onData` | — |
| [Empty data](https://pub.dev/packages/state_widgets#empty-data) | `emptyBuilder` | `onEmpty` | ✅ |

Only `dataBuilder` is required. A state without a builder of its own shows the app's default widget.

Learn more in [state_widgets › Async state widgets](https://pub.dev/packages/state_widgets#async-state-widgets).

<!-- #endinclude -->

The retry of an error and the reload of empty data run on the notifier the widget shows.

### Default widgets

<!-- #include state_widgets:default-widgets -->

Most screens show the same loading indicator, error message, and empty view. Set them once with `AsyncStateWidgetDefaults`, above your app:

```dart
AsyncStateWidgetDefaults(
  loadingBuilder: (context, details, isSliver) =>
      AppLoader(message: details.message, progress: details.progress),
  errorBuilder: (context, details, isSliver) =>
      AppError(message: details.message, onRetry: details.onRetry),
  emptyBuilder: (context, onReload, isSliver) =>
      AppEmpty(onReload: onReload),
  child: const MyApp(),
);
```

Learn more in [state_widgets › Default widgets](https://pub.dev/packages/state_widgets#default-widgets).

<!-- #endinclude -->

## Mutations

<!-- #include mutations:mutation -->

`Mutation<T>` manages the state of asynchronous operations such as signing in, submitting forms, or updating data. It exposes idle, loading, success, and error states so the UI can react to each operation.

<p>
  <img
    src="https://github.com/user-attachments/assets/4a715400-0477-4567-988d-3e16d8e299b4"
    width="400"
    alt="Mutation demo"
  />
</p>

Its state is a `MutationState<T>`:

- `MutationIdle` — nothing has run yet, or the mutation was reset.
- `MutationLoading` — the operation is running.
- `MutationSuccess<T>` — the latest operation succeeded, with its `data`.
- `MutationError` — the latest operation failed, with the original `error`, its `stackTrace`, and user-facing `errorInfo`.

```text
           ┌──→ Success
Idle → Loading
           └──→ Error
```

Learn more in [mutations › Mutation](https://pub.dev/packages/mutations#mutation).

<!-- #endinclude -->

Keep a mutation in a notifier, and dispose it with the notifier:

```dart
class AuthNotifier extends ChangeNotifier {
  final Mutation<User> signIn = Mutation();

  Future<MutationResult<User>> signInWith(String email, String password) {
    return signIn.run(() => api.signIn(email, password));
  }

  @override
  void dispose() {
    signIn.dispose();
    super.dispose();
  }
}
```

Created as a [resource](#resources), shown later, it's disposed for you.

A mutation works with every state widget. Return it from the provided notifier:

```dart
StateBuilder(
  source: (context) => context.source<AuthNotifier>().signIn,
  builder: (context, state, child) => state.when(
    idle: () => const Text('Sign in'),
    loading: () => const CircularProgressIndicator(),
    success: (user) => Text('Welcome, ${user.name}'),
    error: (errorInfo, error, stackTrace) => Text(errorInfo.message),
  ),
);
```

The widget listens to the mutation, not to the notifier that holds it, so it rebuilds only when the mutation's state changes.

`run()` also returns the outcome of that one execution, for example to navigate after a sign-in. Learn more in [mutations › Handling execution results](https://pub.dev/packages/mutations#handling-execution-results).

### MutationGroup

<!-- #include mutations:mutation-group -->

`MutationGroup<T>` keeps an independent `Mutation` for each key. Use it when the same operation runs for many items, such as a delete button on every todo, so that deleting one todo doesn't show every button as loading.

<p>
  <img
    src="https://github.com/user-attachments/assets/06c6d0d3-e764-4b2c-b546-4ed0460cc8fa"
    width="213" height="261"
    alt="MutationGroup demo"
  />
</p>

Learn more in [mutations › MutationGroup](https://pub.dev/packages/mutations#mutationgroup).

<!-- #endinclude -->

Call the group with a key, and run the mutation it returns:

```dart
final MutationGroup<void> deleteTodo = MutationGroup();

deleteTodo(todo.id).run(() => api.deleteTodo(todo.id));
```

Dispose the group with its owner, like a mutation: `deleteTodo.dispose()`.

## Resources

So far, each notifier disposed what it created. Resources are disposed with their owner instead, so you never dispose them yourself. `NotifierResourcesMixin` creates them in a `ChangeNotifier`. Declare them with `late final`:

```dart
class SearchNotifier extends ChangeNotifier with NotifierResourcesMixin {
  late final StateField<String> query = stateField('');
  late final Mutation<void> save = mutation();
  late final MutationGroup<void> deletes = mutationGroup();
  late final Debounce typing = debounce(
    duration: const Duration(milliseconds: 500),
  );
  late final Throttle refreshes = throttle();
}
```

Every resource: `stateField()` · `mutation()` · `mutationGroup()` · `futureTask()` · `streamTask()` · `debounce()` · `throttle()`.

`futureTask()` and `streamTask()` load an `AsyncState` that's part of a larger state. They start loading when they're created, so create them in the constructor rather than with `late final`, as in [One state with an async part](#one-state-with-an-async-part).

`ResourceNotifier` is a `ChangeNotifier` with the mixin already applied. Use `StateResourcesMixin` for the `State` of a `StatefulWidget`:

```dart
class _SearchPageState extends State<SearchPage>
    with StateResourcesMixin<SearchPage> {
  late final StateField<String> query = stateField('');
}
```

### Debounce and throttle

`debounceRun()` and `throttleRun()` use a shared debouncer and throttler. Calls with different keys run independently:

```dart
debounceRun(() => search(query));

throttleRun(() => submit(), key: 'submit');
```

Create your own with `debounce()` and `throttle()` when you need their options, such as a custom duration. Learn more in [rate_kit › Debounce](https://pub.dev/packages/rate_kit#debounce) and [rate_kit › Throttle](https://pub.dev/packages/rate_kit#throttle).

### Disposing your own objects

Call `disposeWith(this)` to dispose something you create yourself with its owner. It works on every `ChangeNotifier`, including Flutter's controllers, on tasks, and on stream subscriptions and timers:

```dart
late final TextEditingController query =
    TextEditingController().disposeWith(this);
```

### One state with an async part

When a screen keeps filters and loaded data in one state, make the async part a field of that state, and load it with `futureTask` or `streamTask`:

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
}
```

Create the task in the constructor, or in `initState` with `StateResourcesMixin`. It starts loading when it's created, and a `late final` initializer would wait until first use. Learn more in [async_state › Tasks](https://pub.dev/packages/async_state#tasks).

Show the async part with `AsyncStateView`. Pass the task as its `operations`, so its empty and error views can reload it:

```dart
StateBuilder(
  source: (context) => context.source<ProductsNotifier>(),
  builder: (context, state, child) => AsyncStateView(
    state: state.products,
    operations: context.source<ProductsNotifier>().productsTask,
    dataBuilder: (context, products, child) =>
        ProductList(filterProducts(products, state.filters)),
  ),
);
```

Learn more in [async_state › AsyncOperations](https://pub.dev/packages/async_state#asyncoperations) and [state_widgets › AsyncStateView](https://pub.dev/packages/state_widgets#asyncstateview).

## Configuration

Configuration is optional. When needed, call `ProviderKit.configure` once at startup:

```dart
void main() {
  ProviderKit.configure(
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

> [!NOTE]
> It's the same as `ChangeNotifierKit.configure`, so call only one of them.

## Observing notifiers

`DebugNotifierObserver` prints the creation, changes, errors, and disposal of every notifier and mutation. For your own logging or analytics, extend `StateObserver`:

```dart
class AnalyticsObserver extends StateObserver {
  @override
  void onError(StateSource<Object?> source, Object error, StackTrace stackTrace) {
    super.onError(source, error, stackTrace);
    crashReporter.record(error, stackTrace);
  }
}
```

It can also override `onCreate`, `onChange`, and `onDispose`.

## Testing

`ProviderKit.configure` can only be called once. If your tests configure it, reset it after each test:

```dart
tearDown(ProviderKit.resetForTesting);
```

## 📖 Learn more

- [In depth](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md) — how an async notifier starts, reloads, handles errors, and shows previous data, plus reusable mixins and custom notifiers.
- [Recipes](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/recipes.md) — pagination and optimistic updates.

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
