<p align="center">
  <img src="../../assets/banners/cubit_kit.png"
   width="100%"
   alt="cubit_kit"
   style="border-radius: 16px;"
   />
</p>

<p align="center">
  <a href="https://github.com/RAMb002/provider_kit/actions/workflows/build.yml"><img src="https://github.com/RAMb002/provider_kit/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="https://app.codecov.io/gh/RAMb002/provider_kit?flags%5B0%5D=cubit_kit"><img src="https://codecov.io/gh/RAMb002/provider_kit/branch/main/graph/badge.svg?flag=cubit_kit" alt="codecov"></a>
  <a href="https://opensource.org/license/bsd-2-clause/"><img src="https://img.shields.io/badge/License-BSD%202--Clause-blue.svg" alt="License: BSD 2-Clause"></a>
</p>

**cubit_kit** is a Flutter toolkit built on [flutter_bloc](https://pub.dev/packages/flutter_bloc), providing Cubits and Blocs that load their own data, reactive widgets, mutations, and lifecycle utilities to help you write less code while keeping your application architecture simple, predictable, and maintainable. Every class is a regular `Cubit` or `Bloc`, so it works with `BlocProvider`, `Bloc.observer`, event transformers, and the other packages of the Bloc ecosystem.

## Features

- **Async Cubits** — `FutureCubit` and `StreamCubit` load their own data and manage its loading, data, and error states.
- **Async Blocs** (experimental) — `SourceBloc` loads any part of its state inside its event handlers, so every state still belongs to an event.
- **Async Safety** — The results of outdated loads are ignored, so a slow response never overwrites newer state.
- **Reactive Widgets** — Builders, listeners, and consumers for responding to state changes and handling side effects.
- **Combined State** — Combine several Cubits and Blocs into a single, typed state.
- **Structured Async States** — Built-in initial, loading, data, empty, and error states with reusable, customizable UI.
- **Mutations** — Handle user-triggered operations with observable states, execution results, and configurable concurrency.
- **Error Mapping & Observation** — Centralize error information, and receive every failed load in `Bloc.observer`.
- **Automatic Resource Disposal** — Automatically dispose mutations, tasks, and other resources when their Cubit or Bloc closes.

## Contents

- [Getting started](#getting-started)
- [State](#state)
  - [SourceCubit](#sourcecubit)
  - [SourceBloc](#sourcebloc)
  - [State widgets](#state-widgets)
- [Async state](#async-state)
  - [FutureCubit](#futurecubit)
  - [StreamCubit](#streamcubit)
  - [Refresh and rebuild](#refresh-and-rebuild)
  - [Async state widgets](#async-state-widgets)
  - [Default widgets](#default-widgets)
- [Mutations](#mutations)
  - [MutationGroup](#mutationgroup)
- [Automatic resource disposal](#automatic-resource-disposal)
- [Configuration](#configuration)
- [Observing Cubits and Blocs](#observing-cubits-and-blocs)
- [Single state object](#single-state-object)
- [Loading data in a Bloc](#loading-data-in-a-bloc)
- [Testing](#testing)
- [Learn more](#learn-more)

---

## Getting started

Add both packages to your `pubspec.yaml`:

```yaml
dependencies:
  cubit_kit: ^0.1.0
  flutter_bloc: ^9.1.1 # For BlocProvider and the other Bloc widgets
```

```dart
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
```

cubit_kit includes [async_state](https://pub.dev/packages/async_state), [state_widgets](https://pub.dev/packages/state_widgets), [mutations](https://pub.dev/packages/mutations), and [rate_kit](https://pub.dev/packages/rate_kit), so its import provides everything shown below. For complete documentation on Cubits, Blocs, and how to provide them, see the [flutter_bloc](https://pub.dev/packages/flutter_bloc) package documentation.

A shop app with one page per feature is available in the [example](example/) folder.

## State

cubit_kit provides base classes for Cubits and Blocs, and widgets that react to their state.

<p>
  <img
    src="https://github.com/user-attachments/assets/e5a1b3d2-6e95-4bcf-aa31-b88a5dd10046"
    width="354"
    height="240"
    alt="State Widgets Demo"
  />
</p>

### SourceCubit

`SourceCubit<S>` is the core Cubit of cubit_kit. It is a regular `Cubit` that the state widgets can listen to, and it disposes the [resources](#automatic-resource-disposal) it creates.

Extend `SourceCubit` and emit states inside your methods, as in every `Cubit`:

```dart
class CounterCubit extends SourceCubit<int> {
  CounterCubit() : super(0);

  void increment() => emit(state + 1);
  void decrement() => emit(state - 1);
}
```

### SourceBloc

`SourceBloc<E, S>` is a regular `Bloc` with the same capabilities. Use it when the state changes in response to events:

```dart
sealed class CounterEvent {
  const CounterEvent();
}

final class CounterIncremented extends CounterEvent {
  const CounterIncremented();
}

class CounterBloc extends SourceBloc<CounterEvent, int> {
  CounterBloc() : super(0) {
    on<CounterIncremented>((event, emit) => emit(state + 1));
  }
}
```

A `SourceBloc` can also load data in its event handlers, as shown in [Loading data in a Bloc](#loading-data-in-a-bloc).

> **Tip:** To use the state widgets with a Cubit or a Bloc that extends another class, add `BlocSourceMixin<S>` to it.

### Providing Cubits and Blocs

Provide every Cubit and Bloc with `BlocProvider`, which also closes it:

```dart
BlocProvider(
  create: (context) => CounterCubit(),
  child: const CounterPage(),
);
```

In callbacks such as `onPressed`, read it with `context.read`:

```dart
FilledButton(
  onPressed: () => context.read<CounterCubit>().increment(),
  child: const Text('Add'),
);
```

### State widgets

<!-- #include state_widgets:state-widgets notifier=Cubit -->

State widgets build UI from the state of a Cubit and respond to its changes. There are three state widgets:

- [`StateBuilder`](https://pub.dev/packages/state_widgets#statebuilder) — rebuilds the UI when the state changes.
- [`StateListener`](https://pub.dev/packages/state_widgets#statelistener) — listens for state changes and performs side effects.
- [`StateConsumer`](https://pub.dev/packages/state_widgets#stateconsumer) — combines listening and rebuilding in one widget.

Each widget also has a [`.select`](https://pub.dev/packages/state_widgets#select-state-widgets) constructor for observing part of the state, and a [`.combine`](https://pub.dev/packages/state_widgets#combined-state-widgets) constructor for combining several Cubits. [`WatchBuilder`](https://pub.dev/packages/state_widgets#watchbuilder) rebuilds from every Cubit read inside its builder.

See [State widgets](https://pub.dev/packages/state_widgets#state-widgets) in the state_widgets documentation for details.

<!-- #endinclude -->

In the `source` of every state widget, look up the Cubit or Bloc with `context.source<B>()`, not `context.watch` or `context.read`:

```dart
StateBuilder(
  source: (context) => context.source<CounterCubit>(),
  builder: (context, count, child) => Text('$count'),
);
```

Only this widget rebuilds when the count changes. `BlocBuilder` and the other widgets of flutter_bloc keep working too.

### Several Cubits

The `.combine` constructors read each Cubit through `.watch`, a getter on the Cubit itself rather than `context.watch`. Look up each Cubit with `context.source`:

```dart
StateBuilder.combine(
  source: (context) => (
    user: context.source<UserCubit>().watch,
    cart: context.source<CartCubit>().watch,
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

### FutureCubit

`FutureCubit<T>` manages asynchronous data loading through a `Future`. Override `build()` to provide the data, and the Cubit manages the corresponding `AsyncState` transitions.

```dart
class ProductsCubit extends FutureCubit<List<Product>> {
  ProductsCubit(this.repository);

  final ProductRepository repository;

  @override
  Future<List<Product>> build() => repository.fetchProducts();
}
```

### StreamCubit

`StreamCubit<T>` manages continuous data updates through a `Stream`. Override `build()` to provide the stream, and the Cubit manages the subscription and the corresponding `AsyncState` transitions.

```dart
class MessagesCubit extends StreamCubit<List<Message>> {
  MessagesCubit(this.chat);

  final ChatRepository chat;

  @override
  Stream<List<Message>> build() => chat.watchMessages();
}
```

Both Cubits start loading as soon as they are created, and accept the following constructor options:

`initialState` (default: `AsyncLoading`) · `startInitialBuild` (default: `true`) · `loadingMessage` (default: `null`)

Set `startInitialBuild` to `false` to start in `AsyncInitial` and load once you call `startBuild()`.

> **Tip:** To control the state transitions yourself, extend `SourceCubit<AsyncState<T>>` and emit each state directly.

### Refresh and rebuild

Use `refresh()` to rerun `build()` with the same inputs, for example for pull to refresh. Use `rebuild()` when an input that determines the result changes, such as a search query or a filter.

When the current state is `AsyncData`, `refresh()` keeps the existing data visible while loading. `rebuild()` shows the loading state until the new result arrives, because the existing data belongs to the previous inputs.

```dart
class SearchCubit extends FutureCubit<List<Product>> {
  SearchCubit(this.repository);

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

Use `stopBuild()` to stop loading and `startBuild()` to start it again, for example to stop listening to a stream while the app is in the background. See [Reloading](doc/in_depth.md#reloading) for details.

> **Outdated builds:** The results of outdated builds are ignored automatically, so a slow response never overwrites newer state. To cancel an outdated request, see [Outdated work](doc/in_depth.md#outdated-work).

Inside the Cubit, use these helpers to update the current state:

`setInitial()` · `setLoading()` · `setData(data)` · `setError(error, stackTrace)`

Use `ensureLoaded()` when a method needs the data. It returns the current data, and loads it first when there is none:

```dart
Future<void> checkout() async {
  final Cart cart = await ensureLoaded();
  await repository.placeOrder(cart);
}
```

### Error handling

When a build fails, the Cubit emits an `AsyncError` with a retry callback. If the Cubit already has data, for example during a refresh, the data is kept, so a failed refresh does not hide what is on screen.

Besides the original error and stack trace, `AsyncError` contains an `ErrorInfo` object with user-facing details, such as a message and an error code. This allows your UI to display `errorInfo.message` without needing to understand individual exception types. The message is created by the `errorInfoMapper` set through the [configuration](#configuration).

Every failure is also passed to `addError`, so the `onError` of the Cubit and `Bloc.observer` receive it. See [Error handling](doc/in_depth.md#error-handling) for details.

### Async state widgets

<!-- #include state_widgets:async-state-widgets notifier=Cubit -->

Async state widgets work with Cubits that hold an `AsyncState`, and show a dedicated UI for each of its states.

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

Look up the async Cubit with `context.source`:

```dart
AsyncStateBuilder(
  source: (context) => context.source<ProductsCubit>(),
  dataBuilder: (context, products, child) => ProductList(products),
);
```

The retry and reload buttons always act on the Cubit that the widget currently shows, including after a provider replaces it.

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

Create a mutation in your Cubit or Bloc with `mutation()`. It is disposed automatically when the Cubit or Bloc closes:

```dart
class AuthCubit extends SourceCubit<User?> {
  AuthCubit(this.api) : super(null);

  final AuthApi api;

  late final Mutation<User> signInMutation = mutation();

  Future<MutationResult<User>> signIn(String email, String password) {
    return signInMutation.run(
      () => api.signIn(email, password),
      onSuccess: emit,
    );
  }
}
```

A mutation works with every state widget. Return it from the provided Cubit:

```dart
StateBuilder(
  source: (context) => context.source<AuthCubit>().signInMutation,
  builder: (context, state, child) => state.when(
    idle: () => const Text('Sign in'),
    loading: () => const CircularProgressIndicator(),
    success: (user) => Text('Welcome, ${user.name}'),
    error: (errorInfo, error, stackTrace) => Text(errorInfo.message),
  ),
);
```

The widget listens to the mutation, not to the Cubit, so it rebuilds only when the state of the mutation changes.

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

Create the group with `mutationGroup()`. Call it with a key to get the mutation of that key, then run it:

```dart
late final MutationGroup<void> deleteMutations = mutationGroup();

Future<void> delete(Todo todo) async {
  await deleteMutations(todo.id).run(() => repository.deleteTodo(todo.id));
}
```

---

## Automatic resource disposal

Every Cubit and Bloc of cubit_kit automatically disposes the resources it creates when it closes, so you do not need to override `close()` for each mutation, task, or debouncer.

Declare the resources with `late final`:

```dart
class NoteCubit extends SourceCubit<String> {
  NoteCubit(this.repository) : super('');

  final NoteRepository repository;

  late final Mutation<void> saveMutation = mutation();
  late final Debounce saveDebounce = debounce(
    duration: const Duration(seconds: 1),
  );

  void edit(String note) {
    emit(note);
    saveDebounce.run(() => saveMutation.run(() => repository.save(note)));
  }
}
```

The following resources are available:

- `mutation()` — creates a `Mutation`.
- `mutationGroup()` — creates a `MutationGroup`.
- `futureTask()` and `streamTask()` — create a task that loads an `AsyncState` that is part of a larger state. See [Single state object](#single-state-object).
- `debounce()` and `throttle()` — create a `Debounce` or a `Throttle` from [rate_kit](https://pub.dev/packages/rate_kit). They are available in Cubits only, because a Bloc uses event transformers instead.

### Debounce and throttle

For simple debounced or throttled operations, use `debounceRun()` and `throttleRun()` instead of creating dedicated instances:

```dart
debounceRun(() => search(query));

throttleRun(() => submit(), key: 'submit');
```

Each Cubit keeps one shared `Debounce` and one shared `Throttle`, created on first use. Calls without a key share the same operation, while calls with different keys run independently.

To configure options such as a custom duration, create your own instances with `debounce()` and `throttle()`. See [Debounce](https://pub.dev/packages/rate_kit#debounce) and [Throttle](https://pub.dev/packages/rate_kit#throttle) in the rate_kit documentation for details.

### Disposing your own objects

Use `disposeWith(this)` to dispose an object together with the Cubit or Bloc that creates it. It works with tasks, mutations, stream subscriptions, and timers:

```dart
class SettingsCubit extends SourceCubit<Settings> {
  SettingsCubit(SettingsRepository repository) : super(const Settings()) {
    repository.watchSettings().listen(emit).disposeWith(this);
  }
}
```

---

## Configuration

Configuration is optional. When needed, call `CubitKit.configure` once at application startup:

```dart
void main() {
  Bloc.observer = const AppBlocObserver();

  CubitKit.configure(
    mutationObserver: const MutationLogger(),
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
- `mutationObserver` — receives the events of every mutation. See [Observing Cubits and Blocs](#observing-cubits-and-blocs).
- `mutationConcurrency` — the concurrency policy of mutations that do not set their own. The default is `parallel`.

> **Note:** `CubitKit.configure` also configures async_state and mutations, so do not call `configureAsyncState` or `configureMutations` yourself.

## Observing Cubits and Blocs

`Bloc.observer` receives the lifecycle events, state changes, and errors of every Cubit and Bloc, as in every Bloc application. This includes the error of every failed load:

```dart
class AppBlocObserver extends BlocObserver {
  const AppBlocObserver();

  @override
  void onError(BlocBase<Object?> bloc, Object error, StackTrace stackTrace) {
    super.onError(bloc, error, stackTrace);
    crashReporter.record(error, stackTrace);
  }
}
```

A mutation is not a Cubit, so it has its own observer. Extend `StateObserver`, and pass it to `CubitKit.configure` as the `mutationObserver`:

```dart
class MutationLogger extends StateObserver {
  const MutationLogger();

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    debugPrint('$change');
  }
}
```

## Single state object

A single state object holds everything a screen shows in one immutable state, such as its filter and its loaded data. Add the asynchronous data to that state as an `AsyncState`:

```dart
class TodosState {
  const TodosState({
    this.filter = TodoFilter.all,
    this.todos = const AsyncLoading(),
  });

  final TodoFilter filter;
  final AsyncState<List<Todo>> todos;

  TodosState copyWith({TodoFilter? filter, AsyncState<List<Todo>>? todos}) {
    return TodosState(
      filter: filter ?? this.filter,
      todos: todos ?? this.todos,
    );
  }
}
```

Load the data with a `futureTask` or `streamTask` [resource](#automatic-resource-disposal). `getState` returns the current `AsyncState`, and `setState` saves the new one:

```dart
class TodosCubit extends SourceCubit<TodosState> {
  TodosCubit(this.repository) : super(const TodosState()) {
    todosTask.startBuild();
  }

  final TodoRepository repository;

  late final FutureTask<List<Todo>> todosTask = futureTask(
    build: () => repository.fetchTodos(state.filter),
    getState: () => state.todos,
    setState: (todos) => emit(state.copyWith(todos: todos)),
  );

  void setFilter(TodoFilter filter) {
    emit(state.copyWith(filter: filter));
    todosTask.rebuild();
  }
}
```

Creating a task loads nothing. Call `startBuild()` in the constructor to start loading together with the Cubit. A task provides the same operations as a `FutureCubit`, including `refresh()`, `invalidate()`, `rebuild()`, and `ensureLoaded()`. See [Tasks](https://pub.dev/packages/async_state#tasks) in the async_state documentation for details.

Show the asynchronous data with `AsyncStateView`, and pass the task as its `operations` so that its empty and error widgets can reload it:

```dart
StateBuilder(
  source: (context) => context.source<TodosCubit>(),
  builder: (context, state, child) => AsyncStateView(
    state: state.todos,
    operations: context.source<TodosCubit>().todosTask,
    dataBuilder: (context, todos, child) => TodoList(todos),
  ),
);
```

See [AsyncStateView](https://pub.dev/packages/state_widgets#asyncstateview) in the state_widgets documentation for details.

## Loading data in a Bloc

> **Important:** Tasks in a Bloc are experimental and can change in any release. The analyzer therefore reports every use of `futureTask()` and `streamTask()` in a Bloc. Add `// ignore: experimental_member_use` above the task to accept this. Tasks in a Cubit are not affected.

A `SourceBloc` loads its data with the same tasks. Create the task with `futureTask()` or `streamTask()`, and call it in the event handlers that load the data:

```dart
class TodosBloc extends SourceBloc<TodosEvent, TodosState> {
  TodosBloc(this.repository) : super(const TodosState()) {
    on<TodosRequested>((event, emit) => todosTask.refresh());
    on<TodosFilterChanged>((event, emit) {
      emit(state.copyWith(filter: event.filter));
      return todosTask.rebuild();
    });
  }

  final TodoRepository repository;

  late final FutureTask<List<Todo>> todosTask = futureTask(
    build: () => repository.fetchTodos(state.filter),
    loadEvent: const TodosRequested(),
    select: (state) => state.todos,
    update: (state, todos) => state.copyWith(todos: todos),
  );
}
```

- `loadEvent` — the event that loads the data. The task adds it when a widget asks for a reload, so its handler must call `refresh()`.
- `select` and `update` — read and replace the part of the state that the task loads. Leave both out when the whole state is the `AsyncState`.

The task emits its loading, data, and error states through the running event handler, so the handler does not emit them itself. Every state therefore belongs to an event, and transitions, event transformers, and `Bloc.observer` work as usual.

Add the event where the Bloc is created to start loading:

```dart
BlocProvider(
  create: (context) => TodosBloc(repository)..add(const TodosRequested()),
  child: const TodosPage(),
);
```

Show the data as in the previous section. The retry and reload buttons add the `loadEvent`:

```dart
StateBuilder(
  source: (context) => context.source<TodosBloc>(),
  builder: (context, state, child) => AsyncStateView(
    state: state.todos,
    operations: context.source<TodosBloc>().todosTask,
    dataBuilder: (context, todos, child) => TodoList(todos),
  ),
);
```

> **Note:** When the whole state of a Bloc is the `AsyncState`, `AsyncStateBuilder` can show it as well. It has a retry button for errors, but no reload button for empty data, because a Bloc does not implement `AsyncOperations`. Use `AsyncStateView` with `operations` to show both.

Run mutations in event handlers as well. To reload the data after a change, call `invalidate()`, which replaces a load that started before the change:

```dart
on<TodoAdded>((event, emit) async {
  final MutationResult<void> result = await addMutation.run(
    () => repository.addTodo(event.title),
  );
  if (result is MutationSucceeded<void>) {
    await todosTask.invalidate();
  }
});
```

> **Important:** Await every asynchronous call in an event handler, as in every Bloc. Do not use the `sequential` or `droppable` transformer for the event that loads a `streamTask`, because its handler stays open until the stream ends.

See [Tasks in a Bloc](doc/in_depth.md#tasks-in-a-bloc) for details.

## Testing

Test your Cubits and Blocs with [bloc_test](https://pub.dev/packages/bloc_test) as usual. The first state of a `FutureCubit` is set when it is created, so `expect` starts with the state after it:

```dart
blocTest<ProductsCubit, AsyncState<List<Product>>>(
  'loads the products',
  build: () => ProductsCubit(FakeProductRepository()),
  expect: () => [const AsyncData<List<Product>>(fakeProducts)],
);
```

Add `BlocSourceMixin` to a mock, so that the state widgets can listen to it:

```dart
class MockProductsCubit extends MockCubit<AsyncState<List<Product>>>
    with BlocSourceMixin<AsyncState<List<Product>>>
    implements ProductsCubit {}
```

`CubitKit.configure` can only be called once. If your tests configure it, reset the configuration after each test:

```dart
tearDown(CubitKit.resetForTesting);
```

See [Testing](doc/in_depth.md#testing) for details.

## Learn more

- [In depth](doc/in_depth.md) — how Cubits and Blocs start, reload, handle errors, and work with event transformers, as well as reusable mixins, other Bloc packages, and mocks.
- [Recipes](doc/recipes.md) — pagination, optimistic updates, and loads that depend on each other.
- [Example app](example/) — a shop app with one page per feature.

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
