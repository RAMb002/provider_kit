# mutations

[![pub package](https://img.shields.io/pub/v/mutations.svg)](https://pub.dev/packages/mutations)
[![License: BSD 2-Clause](https://img.shields.io/badge/License-BSD%202--Clause-blue.svg)](https://opensource.org/license/bsd-2-clause/)

**mutations** is a pure Dart package for operations that change data, such as signing in, submitting a form, or deleting an item. A `Mutation` runs your operation, publishes its idle, loading, success, and error states, and returns the outcome of each execution. Mutations are `StateSource`s, so they work with any state holder: a plain Dart class, a Flutter `ChangeNotifier`, or any state-management package.

## Features

- **Observable States** — Idle, loading, success, and error states with `when`, `map`, and exhaustive `switch` support.
- **Execution Results** — Every `run()` returns its own result, to react to one execution, such as navigating after a sign-in.
- **Concurrency Policies** — Run overlapping executions in parallel, keep only the latest, ignore them while busy, or queue them.
- **Async Safety** — Outcomes of replaced, reset, or disposed executions are ignored automatically.
- **Cancellation** — Cancel outdated requests with `whenOutdated`, released as soon as each execution ends.
- **Keyed Mutations** — Keep an independent mutation per item with `MutationGroup`, disposed automatically when unused.
- **Error Mapping** — Centralize user-facing error information with a single global mapper.
- **Observability** — Report the creation, changes, errors, and disposal of every mutation to a `StateObserver`.
- **Framework Independent** — Pure Dart, works in Dart and Flutter, with or without a state-management package.

## Contents

- [Getting started](#getting-started)
- [Mutation](#mutation)
  - [Listening to the state](#listening-to-the-state)
  - [Handling MutationState](#handling-mutationstate)
  - [Handling execution results](#handling-execution-results)
  - [Concurrency](#concurrency)
  - [Cancelling outdated work](#cancelling-outdated-work)
  - [Reset and disposal](#reset-and-disposal)
- [MutationGroup](#mutationgroup)
  - [Automatic disposal](#automatic-disposal)
  - [Manual disposal](#manual-disposal)
- [Configuration](#configuration)
- [Error handling](#error-handling)
- [Observing mutations](#observing-mutations)
- [Testing](#testing)

---

## Getting started

Add it to your `pubspec.yaml`:

```yaml
dependencies:
  mutations: ^0.1.0
```

```dart
import 'package:mutations/mutations.dart';
```

Runnable examples for every feature are in the [example](example/) folder.

## Mutation

<!-- #region mutation -->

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

<!-- #endregion -->

Create a mutation once, in the class that owns the operation, and call `run()` each time the operation is performed:

```dart
final class AuthController {
  final Mutation<User> signIn = Mutation<User>();

  Future<MutationResult<User>> signInWith(String email, String password) {
    return signIn.run(() => api.signIn(email, password));
  }

  void dispose() => signIn.dispose();
}
```

Calling `run()` does not create a new mutation. It updates the state of the same instance, so everything listening to it sees the progress.

### Listening to the state

A `Mutation` is a `StateSource`. Read its current `state`, or `subscribe()` to be called with each new state:

```dart
final StateSubscription subscription = signIn.subscribe(
  (MutationState<User> state) => print(state),
);

// Later:
subscription.cancel();
```

Call `cancel()` when you no longer need the updates, for example when the object that subscribed is disposed.

Mutations also provide `data` and `dataOrNull` getters, and `isIdle`, `isLoading`, `isSuccess`, and `isError` checks.

### Handling MutationState

Use `when()` to handle every state:

```dart
final String label = signIn.state.when(
  idle: () => 'Sign in',
  loading: () => 'Signing in...',
  success: (User user) => 'Welcome, ${user.name}',
  error: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
      errorInfo.message,
);
```

Use `maybeWhen()` to handle only the states you need, with `orElse` for the rest, or `whenOrNull()` when the other states need no result:

```dart
final bool isBusy = signIn.state.maybeWhen(
  loading: () => true,
  orElse: () => false,
);
```

`map()`, `maybeMap()`, and `mapOrNull()` work the same way, but receive the complete state objects instead of their values.

### Handling execution results

`run()` returns a `MutationResult<T>` describing the outcome of that specific execution:

- `MutationSucceeded<T>` — the operation succeeded, with its `data`.
- `MutationErrored` — the operation failed, with the `error`, its `stackTrace`, and the mapped `errorInfo`.
- `MutationIgnored` — the execution was ignored, with the `MutationIgnoreReason`.

Errors thrown by the operation are returned as `MutationErrored` rather than rethrown. Use `when()` to handle each outcome:

```dart
final MutationResult<User> result = await auth.signInWith(email, password);

result.when(
  succeeded: (User user) => openHome(user),
  errored: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
      showMessage(errorInfo.message),
  ignored: (MutationIgnoreReason reason) {},
);
```

`run()` also accepts `onSuccess` and `onError` callbacks for that execution. They are called after the matching state is published, and awaited before `run()` completes:

```dart
await signIn.run(
  () => api.signIn(email, password),
  onSuccess: (User user) => session.save(user),
  onError: (Object error, StackTrace stackTrace) => logger.error(error),
);
```

Use `MutationState` to show the current progress, and `MutationResult` to react to one execution. When executions overlap, each `run()` still returns its own result.

### Concurrency

The concurrency policy decides how a `run()` call is handled while another execution is active:

- `parallel` — starts every execution. The state reflects the execution that completes last.
- `latestOnly` — starts every execution, and ignores the outcome of the executions it replaces.
- `ignoreIfBusy` — ignores new executions while one is active.
- `queue` — runs executions one at a time, in order.

The default is `parallel`, and can be changed for every mutation through [`configureMutations`](#configuration). Choose another policy for one mutation through its constructor:

```dart
final Mutation<void> submitOrder = Mutation<void>(
  concurrency: MutationConcurrency.ignoreIfBusy,
);
```

Ignored executions complete with `MutationIgnored` and never change the state or call their callbacks.

### Cancelling outdated work

An execution becomes outdated when a newer one replaces it, or when `reset()` or `dispose()` invalidates it. Its outcome is ignored automatically, but the operation itself still runs to the end. To stop it, pass `whenOutdated` to work that can be cancelled, such as a network request. It is a `Future<void>` that completes when the running execution becomes outdated:

```dart
final Mutation<List<Product>> search = Mutation<List<Product>>(
  concurrency: MutationConcurrency.latestOnly,
);

Future<void> onQueryChanged(String query) async {
  await search.run(
    () => repository.search(query, cancelled: search.whenOutdated),
  );
}
```

Every new query now cancels the previous request. A `MutationGroup` works the same way, per key: `deleteTodo(todo.id).whenOutdated`.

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

- **Cancelling never publishes an error.** The request throws when it is cancelled, but the execution is already outdated, so it completes with `MutationIgnored`, and the state and callbacks are left alone.
- **Nothing is kept afterwards.** `whenOutdated` belongs to the execution that reads it, and is released when that execution ends, together with everything attached to it, such as the `CancelToken`, even when work started by the action outlives the execution. It never completes once the outcome is committed.
- **It is only available inside the action passed to `run()`**, including after its `await`s and in the functions it calls. Reading it anywhere else throws a `StateError`.

Passing `cancelled` is optional at every level. Without it, outdated outcomes are still ignored; the request just runs to the end.

### Reset and disposal

Call `reset()` to return the mutation to `MutationIdle`, for example after showing a success message:

```dart
signIn.reset();
```

After a reset, the mutation works like a new one: the next `run()` starts right away, with every concurrency policy.

> **Important:** `reset()` does not undo a request that was already sent. Do not reset a mutation while it runs an operation that must not happen twice, such as a payment.

Call `dispose()` when the owner of the mutation is disposed. A disposed mutation cannot be used again.

Both ignore the outcome of active executions that have not completed, and of queued executions, and complete their [`whenOutdated`](#cancelling-outdated-work). An outcome that is already committed still completes, and its callbacks still finish.

## MutationGroup

<!-- #region mutation-group -->

`MutationGroup<T>` keeps an independent `Mutation` for each key. Use it when the same operation runs for many items, such as a delete button on every todo, so that deleting one todo does not show every button as loading.

<p>
  <img
    src="https://github.com/user-attachments/assets/06c6d0d3-e764-4b2c-b546-4ed0460cc8fa"
    width="213" height="261"
    alt="MutationGroup demo"
  />
</p>

<!-- #endregion -->

Call the group with a key, and run the mutation it returns:

```dart
final MutationGroup<void> deleteTodo = MutationGroup<void>(
  concurrency: MutationConcurrency.ignoreIfBusy,
);

final Mutation<void> mutation = deleteTodo(todo.id);

await mutation.run(() => api.deleteTodo(todo.id));
```

Calling the group with a key returns the mutation of that key, and creates it on first use. The same key returns the same mutation while the group keeps it, so code that is recreated, such as a list item, finds its state again.

### Automatic disposal

The group disposes a mutation once it is unused: it has no subscriptions and no pending executions. A loading mutation is kept until its executions complete, and a mutation that was never used is kept until it is.

Successes and errors are disposed too, unless they are listed in `keepAliveStates`:

```dart
final MutationGroup<void> deleteTodo = MutationGroup<void>(
  keepAliveStates: <KeepAliveState>{KeepAliveState.error},
);
```

Kept mutations stay in memory until they are disposed, so keep states alive sparingly in large groups.

### Manual disposal

Dispose the mutation of one key, for example when its item is removed:

```dart
deleteTodo.dispose(todo.id);
```

Dispose the whole group when its owner is disposed:

```dart
deleteTodo.dispose();
```

## Configuration

Configure mutations once at application startup with `configureMutations`:

```dart
void main() {
  configureMutations(
    observer: const LoggingObserver(),
    errorInfoMapper: mapError,
    concurrency: MutationConcurrency.ignoreIfBusy,
  );

  // Start the application.
}
```

- `observer` receives the events of every mutation. See [Observing mutations](#observing-mutations).
- `errorInfoMapper` converts errors into user-facing `ErrorInfo`. See [Error handling](#error-handling).
- `concurrency` is the policy of every mutation and group created without one. See [Concurrency](#concurrency).

Configuring is optional. If omitted, nothing observes mutations, they run in `parallel`, and `error.toString()` is used as the error message. `configureMutations` can only be called once: a second call throws a `StateError`.

## Error handling

Besides the original error and stack trace, `MutationError` and `MutationErrored` contain an `ErrorInfo` object with user-facing error details, such as a message and error code. This allows your UI to display a meaningful error through `errorInfo.message` without needing to understand individual exception types.

`ErrorInfoMapper` converts the original error and stack trace into `ErrorInfo`. Set it through `configureMutations`:

```dart
void main() {
  configureMutations(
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

## Observing mutations

A `StateObserver` receives the creation, state changes, failed executions, and disposal of every mutation. Set one through `configureMutations`, for example to log every mutation during development:

```dart
final class LoggingObserver extends StateObserver {
  const LoggingObserver();

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    print('${source.runtimeType}: $change');
  }
}

void main() {
  configureMutations(observer: const LoggingObserver());

  // Start the application.
}
```

A change is reported before it is applied. Errors thrown by the observer are reported to the current zone and never interrupt a mutation.

## Testing

Mutations are plain Dart objects, so they can be tested directly:

```dart
test('creates a todo', () async {
  final Mutation<String> createTodo = Mutation<String>();
  addTearDown(createTodo.dispose);

  final MutationResult<String> result = await createTodo.run(
    () async => 'Buy milk',
  );

  expect(result, isA<MutationSucceeded<String>>());
  expect(createTodo.data, 'Buy milk');
});
```

`configureMutations` can only be called once. If your tests configure it, reset it after each test with `tearDown(resetMutationsForTesting);`.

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
