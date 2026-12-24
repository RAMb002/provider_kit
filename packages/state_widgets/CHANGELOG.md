## 0.1.0

- Add `StateBuilder`, `StateListener`, and `StateConsumer`, which build
  from, listen to, and consume a `StateSource`, with `buildWhen`,
  `listenWhen`, and `callListenerOnInit`. Their `source` callback receives
  the widget's own `BuildContext` and returns the source. It runs on each
  build, so it can look the source up from the widget tree, and only that
  widget follows a source swapped above it.
- Add their `.select` versions, which build from or listen to the part of
  a source's state that `selector` returns, and react only when it changes.
- Add their `.combine` versions, whose `source` callback reads several sources
  through `.watch` and returns them in any shape. It receives the widget's
  own `BuildContext` too.
- Add `WatchBuilder`, which rebuilds from every source its builder reads
  through `.watch`, and the `watch` extension on `StateSource`.
- Add `NestedStateListener` to nest several listeners around one child.
- Add `AsyncStateBuilder`, `AsyncStateListener`, and `AsyncStateConsumer`,
  with a builder or a listener for each case of `AsyncState`, and their
  `.combine` versions, which combine several sources of `AsyncState` into one.
- Add `AsyncStateView`, which builds an `AsyncState` value.
- Show empty data, an empty `Iterable` or `Map`, with `emptyBuilder` and
  `onEmpty`, unless `handleEmpty` is `false`. Their `onReload` callback
  rebuilds a source that implements `AsyncOperations`, so the loading state
  shows while it reloads. `emptyWhen` decides what counts as empty, for data
  of any type.
- Add `operations` to `AsyncStateView`, which its empty widget reloads, and
  which retry an error without its own `onRetry`.
- Add `LoadingStateDetails` and `ErrorStateDetails`. The retry callback uses
  the error's own `onRetry`, or refreshes a source that implements
  `AsyncOperations`.
- Add `AsyncStateWidgetDefaults` for the app's default widgets and message
  resolvers, `AsyncStateWidgetDefaults.override` to change them in a
  subtree, and the `BuildContext` getters `initialStateWidget`,
  `loadingStateWidget`, `errorStateWidget`, `emptyStateWidget`, and
  `resolveMessage`. Without defaults, the widgets show built-in loading,
  error, and empty widgets in the app's theme.
