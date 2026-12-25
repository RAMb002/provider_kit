<p align="center">
  <img src="../../assets/banners/state_core.png"
   width="100%"
   alt="state_core"
   style="border-radius: 16px;"
   />
</p>

<p align="center">
  <a href="https://github.com/RAMb002/state_kit/actions/workflows/build.yml"><img src="https://github.com/RAMb002/state_kit/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="https://app.codecov.io/gh/RAMb002/state_kit?flags%5B0%5D=state_core"><img src="https://codecov.io/gh/RAMb002/state_kit/branch/main/graph/badge.svg?flag=state_core" alt="codecov"></a>
  <a href="https://opensource.org/license/bsd-2-clause/"><img src="https://img.shields.io/badge/License-BSD%202--Clause-blue.svg" alt="License: BSD 2-Clause"></a>
</p>

Shared, framework-independent building blocks for Dart state-management
packages.

- `StateSource`: an object that holds a state and notifies subscribers when it
  changes.
- `StateObserver`: observes changes, errors, creation and disposal of every
  state source.
- `ErrorInfo`: a structured description of an error, with a `message` and an
  optional machine-readable `code`.
- `GenerationGuard`: identifies outdated asynchronous work.
- `disposeWith`: disposes a resource together with its owner.

## State sources

A `StateSource` exposes its current `state`, and `subscribe()` calls a
listener with each new state. Cancel the returned `StateSubscription` when the
updates are no longer needed:

```dart
final StateSubscription subscription = source.subscribe((int state) {
  print('New state: $state');
});

// Later:
subscription.cancel();
```

The current state isn't delivered on subscribe; read `source.state` for it.
After `cancel()` returns, the listener is never called again, and calling
`cancel()` again does nothing.

To implement a source, return a `StateSubscription` whose cancel action removes
that one listener:

```dart
@override
StateSubscription subscribe(StateSourceListener<int> listener) {
  final _Entry entry = _Entry(listener);
  _entries.add(entry);

  return StateSubscription(() {
    entry.isActive = false;
    _entries.remove(entry);
  });
}
```

The rules every source follows are listed on `StateSource`.

## Observer

A `StateObserver` receives the creation, changes, errors, and disposal of the
sources that report to it:

```dart
final class LogObserver extends StateObserver {
  const LogObserver();

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    print('${source.runtimeType}: $change');
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    print('${source.runtimeType} failed: $error');
  }
}
```

Packages whose sources report take the observer through their configuration.
Pass the same observer to each of them to observe every source in one place.
`onChange` is called before the new state is applied, and sources without an
observer skip it entirely.

## Errors

`ErrorInfoMapper` converts an error and its stack trace into `ErrorInfo`.
`resolveErrorInfo` applies a mapper safely. If the mapper throws, the failure
is reported to the current `Zone` and `defaultErrorInfoMapper` is used:

```dart
final ErrorInfo info = resolveErrorInfo(
  error,
  stackTrace,
  mapper: (Object error, StackTrace stackTrace) {
    return const ErrorInfo(message: 'Something went wrong.');
  },
);
```

## Outdated work

`GenerationGuard` identifies outdated asynchronous work. Start a generation
before the work, and apply the result only if no newer generation has started:

```dart
final GenerationGuard guard = GenerationGuard();

Future<void> load() async {
  final int token = guard.next();

  final Result result = await fetch();

  if (!guard.isCurrent(token)) return;

  apply(result);
}
```

## Resources

`disposeWith` disposes a `Disposable`, a `StreamSubscription`, or a `Timer`
together with its owner. The owner implements `ResourceScope`, usually with a
`ResourceOwner`:

```dart
class SearchController implements ResourceScope {
  SearchController(Stream<String> queries) {
    queries.listen(search).disposeWith(this);
  }

  final ResourceOwner _owner = ResourceOwner();

  @override
  void ownResource(void Function() dispose) {
    _owner.own(dispose, onDispose: (callback) => callback());
  }

  void search(String query) {}

  void dispose() => _owner.dispose();
}
```

---

<!-- #include root:contribute -->

### Contribute and connect

- **Bugs and features:** Open an issue in the [issue tracker](https://github.com/RAMb002/state_kit/issues).
- **Contributing:** Pull requests are welcome. Please read the [contributing guide](https://github.com/RAMb002/state_kit/blob/main/CONTRIBUTING.md) first.
- **Connect with me:** [ramprasanth.dev](https://ramprasanth.dev)

<!-- #endinclude -->
