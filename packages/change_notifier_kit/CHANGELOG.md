## 0.1.0

- Add `StateNotifier`, which holds a value and notifies its listeners when it
  changes, and `StateField`, a lightweight value that can be set from
  outside.
- Add `AsyncStateNotifier`, which holds an `AsyncState` set by the notifier
  itself, with `data` and `dataOrNull`.
- Add `FutureNotifier` and `StreamNotifier`, which load their `AsyncState`
  from `build`, and their shared base `AsyncNotifier` for mixins. They
  support `initialState`, `startInitialBuild`, `loadingMessage`,
  `onInitialize`, `startBuild`, `refresh`, `invalidate`, `rebuild`,
  `stopBuild`, `ensureLoaded`, `token`, `whenOutdated`, and the
  `setInitial`, `setLoading`, `setData`, and `setError` helpers. States set
  by outdated builds are ignored.
- Run the `onError` hook only for failures that became the error state, and
  report every failure to the observer.
- Add `ExAsyncStateCacheMixin`, which remembers the last state of each kind,
  such as the previous data while a rebuild loads.
- Add `NotifierResourcesMixin`, `StateResourcesMixin`, and
  `ResourceNotifier`. Their `stateField`, `mutation`, `mutationGroup`,
  `futureTask`, `streamTask`, `debounce`, and `throttle` create resources
  that are disposed with their owner. `futureTask` and `streamTask` load
  one part of a larger state. `StateNotifier` and its subclasses include
  `NotifierResourcesMixin`.
- Add `disposeWith`, which disposes a task, a mutation, a `ChangeNotifier`,
  a `StreamSubscription`, or a `Timer` with a `ResourceScope`: a notifier
  with `NotifierResourcesMixin` or a `State` with `StateResourcesMixin`.
- Add `ChangeNotifierKit.configure`, which sets the `StateObserver`, the
  error mapping, and the default mutation concurrency for every notifier,
  async state, and mutation, and `DebugNotifierObserver`.
- Every notifier is a `ChangeNotifier` and a `StateSource`, so it works with
  `provider`, `ListenableBuilder`, and every widget of state_widgets.
- Add `NotifierBase` in `change_notifier_kit_base.dart`, for custom
  notifiers.
- Re-export async_state, mutations, rate_kit, and state_widgets.
