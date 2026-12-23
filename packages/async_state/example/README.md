# Examples

Each example is a small, runnable Dart program that covers one feature and prints the states it goes through. Run one from the package root:

```sh
dart run example/async_state_example.dart
```

| Example | Shows |
| --- | --- |
| [async_state_example.dart](async_state_example.dart) | Loading data with `FutureTask` and handling every state with `when`. Start here. |
| [stream_task_example.dart](stream_task_example.dart) | Following live updates with `StreamTask`. |
| [refresh_and_rebuild_example.dart](refresh_and_rebuild_example.dart) | Loading again with `refresh()`, and for a new input with `rebuild()`. |
| [ensure_loaded_example.dart](ensure_loaded_example.dart) | Waiting for a task's data in a method with `ensureLoaded()`. |
| [cached_data_example.dart](cached_data_example.dart) | Showing cached data with `publish()` while fresh data loads. |
| [cancellation_example.dart](cancellation_example.dart) | Cancelling outdated requests with `whenOutdated`. |
| [load_more_example.dart](load_more_example.dart) | Loading the next page outside `build` with `token()`. |
| [error_handling_example.dart](error_handling_example.dart) | Mapping errors with `configureAsyncState`, reporting them with `onError`, and retrying. |
| [derived_state_example.dart](derived_state_example.dart) | Deriving a filtered state with `mapData()`. |
| [combine_example.dart](combine_example.dart) | Combining states with `combineInto()`, and reloading tasks together with `AsyncOperations.combine()`. |
| [reusable_task_example.dart](reusable_task_example.dart) | Reusing a task class by extending `FutureTask`. |
