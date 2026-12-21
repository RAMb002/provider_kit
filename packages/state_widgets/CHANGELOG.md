## 0.1.0

- Add `StateBuilder`, `StateListener`, and `StateConsumer`, which build
  from, listen to, and consume a `StateSource`, with `buildWhen`,
  `listenWhen`, and `callListenerOnInit`.
- Add their `.multi` versions, whose `source` callback reads several sources
  through `.watch` and returns them in any shape.
- Add `WatchBuilder`, which rebuilds from every source its builder reads
  through `.watch`, and the `watch` extension on `StateSource`.
- Add `NestedStateListener` to nest several listeners around one child.
- Add `AsyncStateBuilder`, `AsyncStateListener`, and `AsyncStateConsumer`,
  with a builder or a listener for each case of `AsyncState`, and their
  `.multi` versions, which combine several sources of `AsyncState` into one.
  Their `source` callback can also watch plain sources, such as a filter,
  which rebuild the data but never decide the initial, loading, error, or
  empty state.
- Add `AsyncStateView`, which builds an `AsyncState` value.
- Show empty data, an empty `Iterable` or `Map`, with `emptyBuilder` and
  `onEmpty`, unless `handleEmpty` is `false`. Their refresh callback
  refreshes a source that implements `AsyncOperations`. `emptyWhen`
  decides what counts as empty, for data of any type.
- Add `onRefresh` to `AsyncStateView`, for its empty widget's refresh and
  as the retry of an error without its own `onRetry`.
- Add `LoadingStateDetails` and `ErrorStateDetails`. The retry callback uses
  the error's own `onRetry`, or refreshes a source that implements
  `AsyncOperations`.
- Add `AsyncStateWidgetDefaults` for the app's default widgets and message
  resolvers, `AsyncStateWidgetDefaults.override` to change them in a
  subtree, and the `BuildContext` getters `initialStateWidget`,
  `loadingStateWidget`, `errorStateWidget`, `emptyStateWidget`, and
  `resolveMessage`. Without defaults, the widgets show built-in loading,
  error, and empty widgets in the app's theme.
