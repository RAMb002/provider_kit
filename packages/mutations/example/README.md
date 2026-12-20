# Examples

Each example is a small, runnable Dart program that covers one feature and prints what happens. Run one from the package root:

```sh
dart run example/mutations_example.dart
```

| Example | Shows |
| --- | --- |
| [mutations_example.dart](mutations_example.dart) | Running a `Mutation`, subscribing to it, and handling every state with `when`. Start here. |
| [execution_result_example.dart](execution_result_example.dart) | Reacting to one execution with its `MutationResult` and callbacks, with errors mapped by `configureMutations`. |
| [concurrency_example.dart](concurrency_example.dart) | How each `MutationConcurrency` policy handles overlapping executions. |
| [cancellation_example.dart](cancellation_example.dart) | Cancelling replaced searches with `whenOutdated`, so only the latest request runs to the end. |
| [mutation_group_example.dart](mutation_group_example.dart) | An independent mutation per item with `MutationGroup`, disposed automatically when unused. |
| [observer_example.dart](observer_example.dart) | Logging every mutation with a `StateObserver` set through `configureMutations`. |
