# cubit_kit in depth

The [README](../README.md) gets you started. This guide explains how Cubits and Blocs load their data, for when you need the exact behavior.

- [Starting](#starting)
- [Reloading](#reloading)
- [Setting the state](#setting-the-state)
- [Outdated work](#outdated-work)
- [Error handling](#error-handling)
- [Reusable mixins](#reusable-mixins)
- [Tasks in a Bloc](#tasks-in-a-bloc)
- [Other Bloc packages](#other-bloc-packages)
- [Testing](#testing)

## Starting

A `FutureCubit` or `StreamCubit` starts in `AsyncLoading`, and runs its first build in a microtask, right after it is created. `BlocProvider` creates a Cubit when a widget first reads it. Set `lazy: false` on the provider to start loading earlier.

To show something before the first result, such as cached data, pass it as `initialState`. Data and a custom loading state stay on screen while the first build runs. To wait instead, set `startInitialBuild` to `false`: the Cubit starts in `AsyncInitial`, and loads once you call `startBuild()`. `loadingMessage` sets the message of every loading state that the builds show.

For setup that needs the finished Cubit, override `onInitialize`. It runs once, right before the first build:

```dart
@override
void onInitialize() {
  super.onInitialize();
  analytics.log('Products opened');
}
```

A `StreamCubit` cancels its previous subscription before each build. When its stream ends, the state stays as it is.

## Reloading

`refresh()` runs the build again with the same inputs, such as on pull to refresh. The current data stays on screen until the new result replaces it. A refresh during a running build joins that build instead of starting another.

`invalidate()` marks the data as out of date and loads it again. The current data stays on screen too, but a running build is replaced, because it may have read the data before the change:

```dart
Future<void> addProduct(Product product) async {
  await repository.addProduct(product);
  await invalidate();
}
```

`rebuild()` is for when an input of the build changed, such as a search query. It shows loading right away, and replaces the running build. To keep the previous results on screen until the new ones arrive, call `invalidate()` instead.

`stopBuild()` stops the running build, and the state stays as it is. `startBuild()` starts loading again, and keeps the current data on screen until the new data arrives. For example, stop a `StreamCubit` while the app is in the background:

```dart
void onAppHidden() => stopBuild();

void onAppVisible() => startBuild();
```

> **Note:** `startBuild()` listens to a new stream. Events that were sent while it was stopped are missed, unless the source sends them again.

`startBuild()` does nothing when a build has already started, even if that build failed. `invalidate()` loads nothing before the first build, or after `stopBuild()`, because the next build reads the changed data anyway.

`refresh()`, `invalidate()`, and `rebuild()` return a future that completes with the latest build, and fails with its error. You can ignore the future. When you pass it to code that does not handle errors, such as `RefreshIndicator`, catch the error. The Cubit has already reported it:

```dart
RefreshIndicator(
  onRefresh: () =>
      context.read<ProductsCubit>().refresh().catchError((_) {}),
  child: ProductList(products),
);
```

Every async Cubit implements `AsyncOperations`, so code that only loads it can depend on that interface.

## Setting the state

Inside the Cubit, set the state with `emit`, or with a helper:

- `setInitial()` and `setData(data)` emit those states.
- `setLoading()` emits a loading state, with `loadingMessage` unless you pass a `message`, and an optional `progress`.
- `setError(error, stackTrace)` emits an error that retries with `refresh()`, and passes it to `addError`.

The helpers do nothing once the Cubit is closed. `emit` throws then, as in every Cubit.

While a build runs, a state that it sets is applied only if the build is still current. This makes it safe to show cached data while the build goes on:

```dart
@override
Future<List<Product>> build() async {
  final List<Product>? cached = await cache.readProducts();
  if (cached != null) setData(cached);

  return repository.fetchProducts();
}
```

If the request fails, the cached data is kept.

## Outdated work

A build is outdated once `invalidate()` or `rebuild()` replaces it, `stopBuild()` stops it, or the Cubit is closed. Its result is ignored, but its request still runs to the end. To stop the request, listen to `whenOutdated` inside `build`:

```dart
@override
Future<List<Product>> build() {
  final CancelToken cancelToken = CancelToken();
  whenOutdated.then((_) => cancelToken.cancel());
  return repository.search(_query, cancelToken: cancelToken);
}
```

Work outside `build`, such as loading the next page, can be outdated too. Capture a `token()` before the work starts, and check it after each `await`:

```dart
Future<void> loadMore() async {
  final AsyncTaskToken token = this.token();
  final List<Product> next = await repository.fetchNextPage();
  if (token.isOutdated) return;
  setData([...state.data, ...next]);
}
```

A refresh that was already running when you captured the token does not make it outdated. [Pagination](recipes.md#pagination) compares the data instead, which covers that case too.

## Error handling

When a build fails, the Cubit emits an `AsyncError` with a retry callback. When it already has data, the data is kept, so a failed refresh does not hide what is on screen.

Either way, the failure is passed to `addError`. The `onError` of the Cubit and `Bloc.observer` receive every failure once, including those that kept the data:

```dart
@override
void onError(Object error, StackTrace stackTrace) {
  super.onError(error, stackTrace);
  analytics.logError(error);
}
```

To choose the error state that a failure shows, emit it inside `build`, and rethrow the error:

```dart
@override
Future<Profile> build() async {
  try {
    return await repository.fetchProfile();
  } on SessionExpiredException catch (error, stackTrace) {
    emit(AsyncError(error, stackTrace, onRetry: signInAgain));
    rethrow;
  }
}
```

## Reusable mixins

`AsyncCubit` is the shared base of `FutureCubit` and `StreamCubit`, so a mixin on it works with both. For example, to refresh a failed Cubit when the device is back online:

```dart
mixin RefreshWhenOnline<T> on AsyncCubit<T> {
  @override
  void onInitialize() {
    super.onInitialize();
    connectivity.onlineChanges.listen(_onOnlineChanged).disposeWith(this);
  }

  void _onOnlineChanged(bool isOnline) {
    if (isOnline && state.isError) refresh();
  }
}

class ProductsCubit extends FutureCubit<List<Product>>
    with RefreshWhenOnline<List<Product>> {
  // ...
}
```

Always call `super`. To do something on every refresh, override `refresh()`. The retry button, `invalidate()`, and `ensureLoaded()` use the override too.

## Tasks in a Bloc

> **Important:** Tasks in a Bloc are experimental and can change in any release.

A Bloc emits states only while an event handler runs. The tasks of a `SourceBloc` follow the same rule:

| Where the load is requested | What happens |
| --- | --- |
| In an event handler | The load starts at once. Its states belong to the event, and the handler stays open until the load is done. |
| Outside a handler, for example by a retry button | The task adds its `loadEvent`, and the handler of that event starts the load. |
| In a handler that a transformer has cancelled | Nothing, as with `emit` in such a handler. |

This applies to `refresh()`, `invalidate()`, `rebuild()`, and `ensureLoaded()`. Requests made before the `loadEvent` is handled share one event, and a requested `rebuild()` still shows loading, although the handler calls `refresh()`.

`startBuild()` loads only once, so it is not for handlers, where it throws. In the constructor of a Bloc, it adds the `loadEvent`, like adding the event where the Bloc is created.

`stopBuild()` needs no event. It ends the handler of the load that it stops, and an event that was added before it still loads. To load again, call `refresh()` in a handler, or `startBuild()` outside one.

### Futures

In a handler, `await todosTask.refresh()` stops the handler when the load fails. The failure is already in the state, and the Bloc reports it once, so you do not need to catch it.

Outside a handler, the future completes normally when the load is done, even if it failed. You can pass it to a `RefreshIndicator` directly:

```dart
RefreshIndicator(
  onRefresh: context.read<TodosBloc>().todosTask.refresh,
  child: TodoList(todos),
);
```

`ensureLoaded()` returns the data in both places, and fails when there is none:

```dart
on<OrderPlaced>((event, emit) async {
  final Cart cart = await cartTask.ensureLoaded();
  await orderMutation.run(() => repository.placeOrder(cart));
});
```

### Several tasks

A Bloc can have any number of tasks, each with its own `loadEvent`. Use `AsyncOperations.combine` to load several of them with one event:

```dart
on<HomeOpened>(
  (event, emit) =>
      AsyncOperations.combine([todosTask, profileTask]).refresh(),
);
on<TodosRequested>((event, emit) => todosTask.refresh());
on<ProfileRequested>((event, emit) => profileTask.refresh());
```

A retry then reloads only the task that failed.

### Event transformers

A handler stays open until its loads are done, so a transformer applies to the whole load:

- The default transformer and `concurrent` — `refresh()` joins a running load, while `invalidate()` and `rebuild()` replace it, so the newest input wins.
- `restartable` — the newest handler takes over. The states of the load are emitted for its event.
- `droppable` — events that arrive during a load are dropped, including the `loadEvent` that `invalidate()` or `rebuild()` adds outside a handler. Do not use it for an event that changes an input, such as a filter, because the newest input would be ignored.
- `sequential` — the next event waits until the load is done, and then loads again.

The handler of a `streamTask` stays open until its stream ends or is replaced, as with `emit.forEach`. With `sequential` or `droppable`, every later event of that type would wait or be dropped, so do not use them for the event that loads a stream.

### Changing the loaded data

To change the loaded data in a handler, emit it as part of the state:

```dart
on<TodoRemoved>((event, emit) {
  final List<Todo> todos = [
    for (final Todo todo in state.todos.data)
      if (todo.id != event.id) todo,
  ];
  emit(state.copyWith(todos: AsyncData(todos)));
});
```

Inside `build`, use `publish()`, which is ignored once the build is outdated:

```dart
late final FutureTask<List<Todo>> todosTask = futureTask(
  build: () async {
    final List<Todo>? cached = await cache.readTodos();
    if (cached != null) todosTask.publish(AsyncData(cached));

    return repository.fetchTodos();
  },
  loadEvent: const TodosRequested(),
  select: (state) => state.todos,
  update: (state, todos) => state.copyWith(todos: todos),
);
```

`publish()` throws outside an event handler, because a Bloc cannot emit there.

### Closing

Closing a Bloc stops its loads. As in every Bloc, the events that were added before are still handled, and their mutations still run.

## Other Bloc packages

Every class is a regular Cubit or Bloc, so other packages work as usual. For example, [hydrated_bloc](https://pub.dev/packages/hydrated_bloc) shows the stored data at once, while the first build loads the new data:

```dart
class ProductsCubit extends FutureCubit<List<Product>>
    with HydratedMixin<AsyncState<List<Product>>> {
  ProductsCubit(this.repository) {
    hydrate();
  }

  final ProductRepository repository;

  @override
  Future<List<Product>> build() => repository.fetchProducts();

  @override
  AsyncState<List<Product>> fromJson(Map<String, dynamic> json) {
    return AsyncData(productsFromJson(json));
  }

  @override
  Map<String, dynamic>? toJson(AsyncState<List<Product>> state) {
    return state.isData ? productsToJson(state.data) : null;
  }
}
```

Return `null` from `toJson` for the other states, so that they do not replace the stored data.

With [replay_bloc](https://pub.dev/packages/replay_bloc), override `shouldReplay` so that undo and redo skip the loading and error states:

```dart
@override
bool shouldReplay(AsyncState<Note> state) => state.isData;
```

[bloc_lint](https://pub.dev/packages/bloc_lint) recommends the rule `avoid_public_fields`, because a Cubit or Bloc should expose its data only through its state. The rule also reports public tasks and mutations, although widgets use them to run operations. Allow each of them with a comment, so that the rule still reports public data:

```dart
// ignore: avoid_public_fields
late final Mutation<void> addMutation = mutation();
```

## Testing

A failed load is also an error of its Cubit or Bloc, so pass `errors` to `blocTest`:

```dart
blocTest<TodosBloc, TodosState>(
  'shows an error when the request fails',
  build: () => TodosBloc(OfflineTodoRepository()),
  act: (bloc) => bloc.add(const TodosRequested()),
  verify: (bloc) => expect(bloc.state.todos.isError, isTrue),
  errors: () => [isA<OfflineException>()],
);
```

The state of `seed` is set before the first build, which then keeps its data like a refresh.

To show a mock in a state widget, add `BlocSourceMixin` to it:

```dart
class MockProductsCubit extends MockCubit<AsyncState<List<Product>>>
    with BlocSourceMixin<AsyncState<List<Product>>>
    implements ProductsCubit {}

final MockProductsCubit cubit = MockProductsCubit();
whenListen(
  cubit,
  Stream.value(const AsyncData<List<Product>>([])),
  initialState: const AsyncLoading<List<Product>>(),
);
```

Write the type of the states, as shown. Without it, Dart infers a type that `whenListen` cannot use.

When a widget passes the task of a Bloc to `AsyncStateView`, mock the task as well:

```dart
class MockTodosTask extends Mock implements FutureTask<List<Todo>> {}

when(() => bloc.todosTask).thenReturn(MockTodosTask());
```
