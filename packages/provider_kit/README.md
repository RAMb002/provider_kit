<p align="center">
  <img src="../../assets/banners/provider_kit.png"
   width="100%"
   alt="provider_kit"
   style="border-radius: 16px;"
   />
</p>

<p align="center">
  <a href="https://github.com/RAMb002/provider_kit/actions/workflows/build.yml"><img src="https://github.com/RAMb002/provider_kit/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="https://app.codecov.io/gh/RAMb002/provider_kit?flags%5B0%5D=provider_kit"><img src="https://codecov.io/gh/RAMb002/provider_kit/branch/main/graph/badge.svg?flag=provider_kit" alt="codecov"></a>
  <a href="https://opensource.org/license/bsd-2-clause/"><img src="https://img.shields.io/badge/License-BSD%202--Clause-blue.svg" alt="License: BSD 2-Clause"></a>
</p>

**provider_kit** is a Flutter toolkit built on Flutter's `ChangeNotifier`, providing reusable notifiers, reactive widgets, mutations, and lifecycle utilities to help you write less code while keeping your application architecture simple, predictable, and maintainable. It works alongside the [provider](https://pub.dev/packages/provider) package for dependency injection and accessing notifiers from the widget tree.

## Features

- **Specialized Notifiers** — Manage simple state, futures, and streams with dedicated notifier types.
- **Async Safety** — `FutureNotifier` and `StreamNotifier` ignore the results of outdated builds.
- **Reactive Widgets** — Builders, listeners, and consumers for responding to state changes and handling side effects.
- **Provider Lookups** — Resolve provided notifiers with `context.source`, and follow them when a provider replaces them.
- **Combined State** — Combine several notifiers into a single, typed state.
- **Structured Async States** — Built-in initial, loading, data, empty, and error states with reusable, customizable UI.
- **Mutations** — Handle user-triggered operations with observable states, execution results, and configurable concurrency.
- **State Fields** — Manage supporting values with a `StateField`, independently from a notifier's main state.
- **Error Mapping & Observation** — Centralize error information and monitor notifier lifecycle events and state changes.
- **Automatic Resource Disposal** — Automatically dispose mutations, tasks, and other resources together with their notifier.

## Contents

- [Getting started](#getting-started)
- [State](#state)
  - [StateNotifier](#statenotifier)
  - [StateField](#statefield)
  - [State widgets](#state-widgets)
- [Async state](#async-state)
  - [FutureNotifier](#futurenotifier)
  - [StreamNotifier](#streamnotifier)
  - [Refresh and rebuild](#refresh-and-rebuild)
  - [AsyncStateNotifier](#asyncstatenotifier)
  - [Async state widgets](#async-state-widgets)
  - [Default widgets](#default-widgets)
- [Mutations](#mutations)
  - [MutationGroup](#mutationgroup)
- [Automatic resource disposal](#automatic-resource-disposal)
- [Configuration](#configuration)
- [Observing notifiers](#observing-notifiers)
- [Single state object](#single-state-object)
- [Testing](#testing)
- [Learn more](#learn-more)

---

## Getting started

Add both packages to your `pubspec.yaml`:

```yaml
dependencies:
  provider_kit: ^0.6.0
  provider: ^6.1.5 # For dependency injection
```

```dart
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
```

provider_kit includes [change_notifier_kit](https://pub.dev/packages/change_notifier_kit), so its import provides everything shown below. For complete documentation on dependency injection, see the [provider](https://pub.dev/packages/provider) package documentation.

## State

provider_kit provides reusable notifiers and widgets for managing application state and reacting to state changes.

<p>
  <img
    src="https://github.com/user-attachments/assets/e5a1b3d2-6e95-4bcf-aa31-b88a5dd10046"
    width="354"
    height="240"
    alt="State Widgets Demo"
  />
</p>

### StateNotifier

`StateNotifier` is the core notifier of provider_kit. It is similar to Flutter's `ValueNotifier`, but provides additional capabilities for building application state.

Extend `StateNotifier` and update its `state` inside your methods. Listeners are notified only when the new state differs from the current one.

```dart
class CounterNotifier extends StateNotifier<int> {
  CounterNotifier() : super(0);

  void increment() => state++;
  void decrement() => state--;
}
```

### StateField

`StateField<T>` is a lightweight reactive value for managing supporting state independently from a notifier's main state. It is useful for values such as search queries, filters, sorting options, and UI preferences.

```dart
final StateField<String> query = StateField<String>('');

query.state = 'shoes';
```

Unlike the state of a `StateNotifier`, the state of a `StateField` can be set from outside. Call `query.dispose()` when the `StateField` is no longer needed, or create it as a [resource](#automatic-resource-disposal) to have it disposed automatically.

### Providing notifiers

Every notifier is a `ChangeNotifier`, so provide it with `ChangeNotifierProvider`, which also disposes it:

```dart
ChangeNotifierProvider(
  create: (context) => CounterNotifier(),
  child: const CounterPage(),
);
```

In callbacks such as `onPressed`, read the notifier with provider's `context.read`:

```dart
FilledButton(
  onPressed: () => context.read<CounterNotifier>().increment(),
  child: const Text('Add'),
);
```

### State widgets

<!-- #include state_widgets:state-widgets -->

State widgets build UI from the state of a notifier and respond to its changes. There are three state widgets:

- [`StateBuilder`](https://pub.dev/packages/state_widgets#statebuilder) — rebuilds the UI when the state changes.
- [`StateListener`](https://pub.dev/packages/state_widgets#statelistener) — listens for state changes and performs side effects.
- [`StateConsumer`](https://pub.dev/packages/state_widgets#stateconsumer) — combines listening and rebuilding in one widget.

Each widget also has a [`.select`](https://pub.dev/packages/state_widgets#select-state-widgets) constructor for observing part of the state, and a [`.combine`](https://pub.dev/packages/state_widgets#combined-state-widgets) constructor for combining several notifiers. [`WatchBuilder`](https://pub.dev/packages/state_widgets#watchbuilder) rebuilds from every notifier read inside its builder.

See [State widgets](https://pub.dev/packages/state_widgets#state-widgets) in the state_widgets documentation for details.

<!-- #endinclude -->

In the `source` of every state widget, look up the notifier with `context.source<P>()`, not provider's `context.watch` or `context.read`:

```dart
StateBuilder(
  source: (context) => context.source<CounterNotifier>(),
  builder: (context, count, child) => Text('$count'),
);
```

Only this widget rebuilds when the count changes.

### Several notifiers

The `.combine` constructors read each notifier through `.watch`, a getter on the notifier itself rather than provider's `context.watch`. Look up each notifier with `context.source`:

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

`WatchBuilder` works the same way, inside its builder.

---

## Async state

<!-- #include async_state:async-state -->

`AsyncState<T>` represents the different states of asynchronous data:

- `AsyncInitial` — no work has been requested yet.
- `AsyncLoading` — work is in progress, with an optional `message` and `progress`.
- `AsyncData<T>` — the latest successful value.
- `AsyncError` — the latest failure, with the original `error`, its `stackTrace`, user-facing `errorInfo`, and an optional `onRetry` callback.

States are immutable and compare by value. `AsyncState<T>` also provides `data` and `dataOrNull` getters, and `isInitial`, `isLoading`, `isData`, and `isError` checks.

See [AsyncState](https://pub.dev/packages/async_state#asyncstate) in the async_state documentation for details.

<!-- #endinclude -->

### FutureNotifier

`FutureNotifier<T>` manages asynchronous data loading through a `Future`. Override `build()` to provide the data, and the notifier manages the corresponding `AsyncState` transitions.

```dart
class ProductsNotifier extends FutureNotifier<List<Product>> {
  ProductsNotifier(this.repository);

  final ProductRepository repository;

  @override
  Future<List<Product>> build() => repository.fetchProducts();
}
```

### StreamNotifier

`StreamNotifier<T>` manages continuous data updates through a `Stream`. Override `build()` to provide the stream, and the notifier manages the subscription and the corresponding `AsyncState` transitions.

```dart
class MessagesNotifier extends StreamNotifier<List<Message>> {
  MessagesNotifier(this.chat);

  final ChatRepository chat;

  @override
  Stream<List<Message>> build() => chat.watchMessages();
}
```

Both notifiers start loading as soon as they are created, and accept the following constructor options:

`initialState` (default: `AsyncLoading`) · `startInitialBuild` (default: `true`) · `loadingMessage` (default: `null`)

Set `startInitialBuild` to `false` to start in `AsyncInitial` and load once you call `startBuild()`.

### Refresh and rebuild

Use `refresh()` to rerun `build()` with the same inputs, for example for pull to refresh. Use `rebuild()` when an input that determines the result changes, such as a search query or a filter.

When the current state is `AsyncData`, `refresh()` keeps the existing data visible while loading. `rebuild()` shows the loading state until the new result arrives, because the existing data belongs to the previous inputs. To keep the previous results visible instead, see [Showing the previous data](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md#showing-the-previous-data).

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

Use `invalidate()` to load the data again after a change, such as saving a product. It keeps the existing data visible like `refresh()`, but replaces a build that is already running, because that build may have read the data before the change:

```dart
Future<void> addProduct(Product product) async {
  await repository.addProduct(product);
  await invalidate();
}
```

Use `stopBuild()` to stop loading and `startBuild()` to start it again, for example to stop listening to a stream while the app is in the background. See [Reloading](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md#reloading) for details.

> **Outdated builds:** The results of outdated builds are ignored automatically, so a slow response never overwrites newer state. To cancel an outdated request, see [Outdated work](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md#outdated-work).

Inside the notifier, use these helpers to update the current state:

`setInitial()` · `setLoading()` · `setData(data)` · `setError(error, stackTrace)`

Use `ensureLoaded()` when a method needs the data. It returns the current data, and loads it first when there is none:

```dart
Future<void> checkout() async {
  final Cart cart = await ensureLoaded();
  await repository.placeOrder(cart);
}
```

### Error handling

When a build fails, the notifier publishes an `AsyncError` with a retry callback. If the notifier already has data, for example during a refresh, the data is kept, so a failed refresh does not hide what is on screen.

Besides the original error and stack trace, `AsyncError` contains an `ErrorInfo` object with user-facing details, such as a message and an error code. This allows your UI to display `errorInfo.message` without needing to understand individual exception types. The message is created by the `errorInfoMapper` set through the [configuration](#configuration).

To react to errors inside the notifier, override `onError`. See [Error handling](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md#error-handling) for details.

### AsyncStateNotifier

`AsyncStateNotifier<T>` is a base class for managing an `AsyncState<T>` yourself. Extend it when you want to control the state transitions directly.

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

For common asynchronous workflows, use `FutureNotifier` or `StreamNotifier`, which manage these transitions automatically.

### Async state widgets

<!-- #include state_widgets:async-state-widgets -->

Async state widgets work with notifiers that hold an `AsyncState`, and show a dedicated UI for each of its states.

<p>
  <img
    src="https://github.com/user-attachments/assets/0a8736e6-56c3-4c8d-9774-5a67a9954396"
    width="325.5"
    height="262.5"
    alt="Async State Widgets Demo"
  />
</p>

There are three async state widgets:

- `AsyncStateBuilder` — builds the UI for the current state.
- `AsyncStateListener` — performs side effects when a state is reached.
- `AsyncStateConsumer` — combines listening and building in one widget.

Each state has its own builder, and only `dataBuilder` is required. The other states show the app's default widgets.

See [Async state widgets](https://pub.dev/packages/state_widgets#async-state-widgets) in the state_widgets documentation for details.

<!-- #endinclude -->

Look up the async notifier with `context.source`:

```dart
AsyncStateBuilder(
  source: (context) => context.source<ProductsNotifier>(),
  dataBuilder: (context, products, child) => ProductList(products),
);
```

The retry and reload buttons always act on the notifier that the widget currently shows, including after a provider replaces it.

### Default widgets

<!-- #include state_widgets:default-widgets -->

Most screens show the same loading indicator, error message, and empty view. `AsyncStateWidgetDefaults` configures these widgets once for the whole app. Place it above your app:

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

See [Default widgets](https://pub.dev/packages/state_widgets#default-widgets) in the state_widgets documentation for details.

<!-- #endinclude -->

---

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

See [Mutation](https://pub.dev/packages/mutations#mutation) in the mutations documentation for details.

<!-- #endinclude -->

Create a mutation in your notifier, and dispose it together with the notifier:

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

To have the mutation disposed automatically, create it as a [resource](#automatic-resource-disposal).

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

The widget listens to the mutation, not to the notifier, so it rebuilds only when the state of the mutation changes.

`run()` also returns a `MutationResult` describing the outcome of that specific execution, for example to navigate after a successful sign-in. See [Handling execution results](https://pub.dev/packages/mutations#handling-execution-results) in the mutations documentation for details.

### MutationGroup

<!-- #include mutations:mutation-group -->

`MutationGroup<T>` keeps an independent `Mutation` for each key. Use it when the same operation runs for many items, such as a delete button on every todo, so that deleting one todo does not show every button as loading.

<p>
  <img
    src="https://github.com/user-attachments/assets/06c6d0d3-e764-4b2c-b546-4ed0460cc8fa"
    width="213" height="261"
    alt="MutationGroup demo"
  />
</p>

See [MutationGroup](https://pub.dev/packages/mutations#mutationgroup) in the mutations documentation for details.

<!-- #endinclude -->

Call the group with a key to get the mutation of that key, then run it:

```dart
final MutationGroup<void> deleteTodo = MutationGroup();

deleteTodo(todo.id).run(() => api.deleteTodo(todo.id));
```

Dispose the group together with the notifier, just like a mutation: `deleteTodo.dispose()`.

---

## Automatic resource disposal

Every notifier of provider_kit automatically disposes the resources it creates when it is disposed, so you do not need to override `dispose()` for each `StateField`, mutation, or debouncer.

Declare the resources with `late final`:

```dart
class NoteNotifier extends StateNotifier<String> {
  NoteNotifier(this.repository) : super('');

  final NoteRepository repository;

  late final Mutation<void> saveMutation = mutation();
  late final Debounce saveDebounce = debounce(
    duration: const Duration(seconds: 1),
  );

  void edit(String note) {
    state = note;
    saveDebounce.run(() => saveMutation.run(() => repository.save(note)));
  }
}
```

The following resources are available:

- `stateField()` — creates a `StateField`.
- `mutation()` — creates a `Mutation`.
- `mutationGroup()` — creates a `MutationGroup`.
- `futureTask()` and `streamTask()` — create a task that loads an `AsyncState` that is part of a larger state.
- `debounce()` and `throttle()` — create a `Debounce` or a `Throttle` from [rate_kit](https://pub.dev/packages/rate_kit).

A task loads nothing until it is started, for example with `startBuild()` in the constructor, as shown in [Single state object](#single-state-object).

The same methods are available outside these notifiers:

- `ResourceNotifier` — a `ChangeNotifier` without a state, for classes that only need resources.
- `NotifierResourcesMixin` — adds the methods to a `ChangeNotifier` that extends another class.
- `StateResourcesMixin` — adds the methods to the `State` of a `StatefulWidget`:

```dart
class _SearchPageState extends State<SearchPage>
    with StateResourcesMixin<SearchPage> {
  late final StateField<String> query = stateField('');
}
```

### Debounce and throttle

For simple debounced or throttled operations, use `debounceRun()` and `throttleRun()` instead of creating dedicated instances:

```dart
debounceRun(() => search(query));

throttleRun(() => submit(), key: 'submit');
```

Each notifier keeps one shared `Debounce` and one shared `Throttle`, created on first use. Calls without a key share the same operation, while calls with different keys run independently.

To configure options such as a custom duration, create your own instances with `debounce()` and `throttle()`. See [Debounce](https://pub.dev/packages/rate_kit#debounce) and [Throttle](https://pub.dev/packages/rate_kit#throttle) in the rate_kit documentation for details.

### Disposing your own objects

Use `disposeWith(this)` to dispose an object together with the notifier or the `State` that creates it. It works with every `ChangeNotifier`, including Flutter's controllers, as well as with tasks, mutations, stream subscriptions, and timers:

```dart
late final TextEditingController query =
    TextEditingController().disposeWith(this);
```

---

## Configuration

Configuration is optional. When needed, call `ProviderKit.configure` once at application startup:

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

- `errorInfoMapper` — converts errors into the `ErrorInfo` of every `AsyncError` and `MutationError`. If omitted, `error.toString()` is used as the message.
- `observer` — receives the events of every notifier and mutation. See [Observing notifiers](#observing-notifiers).
- `mutationConcurrency` — the concurrency policy of mutations that do not set their own. The default is `parallel`.

> **Note:** `ProviderKit.configure` is equivalent to `ChangeNotifierKit.configure`, and also configures async_state and mutations. Call only one of these configuration functions.

## Observing notifiers

`StateObserver` lets you monitor the lifecycle and state changes of every notifier and mutation. It is useful for debugging, logging, analytics, and other application-wide monitoring.

Use `DebugNotifierObserver` during development. It uses `debugPrint` to log the creation, state changes, errors, and disposal of every notifier and mutation:

```dart
ProviderKit.configure(observer: const DebugNotifierObserver());
```

For custom logging or analytics, extend `StateObserver` and override `onCreate`, `onChange`, `onError`, or `onDispose`:

```dart
class AnalyticsObserver extends StateObserver {
  @override
  void onError(StateSource<Object?> source, Object error, StackTrace stackTrace) {
    super.onError(source, error, stackTrace);
    crashReporter.record(error, stackTrace);
  }
}
```

## Single state object

A single state object holds everything a screen shows in one immutable state, such as its filters and its loaded data. Add the asynchronous data to that state as an `AsyncState`, and load it with a `futureTask` or `streamTask` [resource](#automatic-resource-disposal):

```dart
typedef ProductFilters = ({String query, Category? category});

typedef ProductsState = ({
  ProductFilters filters,
  AsyncState<List<Product>> products,
});

class ProductsNotifier extends StateNotifier<ProductsState> {
  ProductsNotifier(this.repository)
    : super((filters: (query: '', category: null), products: AsyncLoading())) {
    _products.startBuild();
  }

  final ProductRepository repository;

  late final FutureTask<List<Product>> _products = futureTask(
    build: repository.fetchProducts,
    getState: () => state.products,
    setState: (products) =>
        state = (filters: state.filters, products: products),
  );

  /// Lets views reload the products, without publishing or disposing.
  AsyncOperations get productsTask => _products;
}
```

Creating a task loads nothing. Call `startBuild()` in the constructor, or in `initState` when using `StateResourcesMixin`, to load the data right away. See [Tasks](https://pub.dev/packages/async_state#tasks) in the async_state documentation for details.

Show the asynchronous data with `AsyncStateView`, and pass the task as its `operations` so that its empty and error widgets can reload it:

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

See [AsyncOperations](https://pub.dev/packages/async_state#asyncoperations) in the async_state documentation and [AsyncStateView](https://pub.dev/packages/state_widgets#asyncstateview) in the state_widgets documentation for details.

## Testing

`ProviderKit.configure` can only be called once. If your tests configure it, reset the configuration after each test:

```dart
tearDown(ProviderKit.resetForTesting);
```

## Learn more

- [In depth](https://github.com/RAMb002/provider_kit/blob/main/packages/change_notifier_kit/doc/in_depth.md) — how an async notifier starts, reloads, handles errors, and shows previous data, as well as reusable mixins and custom notifiers.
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
