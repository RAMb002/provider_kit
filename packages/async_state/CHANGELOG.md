## 0.1.0

- Add `AsyncState` with `AsyncInitial`, `AsyncLoading`, `AsyncData` and
  `AsyncError`.
- Add `configureAsyncState` for global error mapping.
- Add `RetryCallback`, the type of `AsyncError.onRetry`.
- Add `AsyncState.mapData` to derive a state by transforming its data.
- Add `FutureTask` and `StreamTask`, and their common `AsyncTask` interface.
- Add `AsyncTask.startBuild` and `AsyncTask.stopBuild` to start and stop
  loading.
- Add `AsyncTask.refresh`, `AsyncTask.invalidate`, and `AsyncTask.rebuild` to
  load again: the same data, after a change, or for new inputs.
- Add `AsyncTask.whenOutdated` to cancel work in `build`, such as a network
  request, once the build becomes outdated.
- Add `AsyncTask.token` and `AsyncTaskToken` to detect outdated work outside
  `build`.
- Add `AsyncTask.ensureLoaded` to wait for a task's data.
- Add `AsyncTask.onInitialize`, which runs once before the first build, and
  `AsyncTask.state`, which returns the current state, for lifecycle mixins on
  tasks.
- Add `combine` and `combineInto` to combine a record of two to ten
  `AsyncState`s, or a list of them, into one.
- Add `AsyncOperations`, the interface of every `AsyncTask` that only loads
  its state, and `AsyncOperations.combine` to load several of them together.
