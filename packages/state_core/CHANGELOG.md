## 0.1.0

- Add `StateSource` and `StateSubscription`, a framework-independent contract
  for reading a state and subscribing to its changes.
- Add `StateObserver` and `StateChange` to observe changes, errors, creation
  and disposal of every state source.
- Add `ErrorInfo` and `ErrorInfoMapper`.
- Add `resolveErrorInfo` and `defaultErrorInfoMapper`.
- Add `GenerationGuard` for detecting stale asynchronous work, with
  `whenOutdated` to stop work as soon as its generation becomes outdated.
- Add `disposeWith`, `Disposable`, `ResourceScope`, and `ResourceOwner`.
