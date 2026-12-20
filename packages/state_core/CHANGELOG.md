## 0.1.0

- Add `ErrorInfo` and `ErrorInfoMapper`.
- Add `resolveErrorInfo` and `defaultErrorInfoMapper`.
- Add `GenerationGuard` for detecting stale asynchronous work, with
  `whenOutdated` to stop work as soon as its generation becomes outdated.
