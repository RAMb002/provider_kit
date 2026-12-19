# state_core

Shared, framework-independent building blocks for Dart state-management
packages.

- `ErrorInfo`: a structured description of an error, with a `message` and an
  optional machine-readable `code`.
- `ErrorInfoMapper`: converts an error and its stack trace into `ErrorInfo`.
- `resolveErrorInfo`: applies a mapper safely. If the mapper throws, the failure
  is reported to the current `Zone` and `defaultErrorInfoMapper` is used.

```dart
final info = resolveErrorInfo(
  error,
  stackTrace,
  mapper: (error, stackTrace) => ErrorInfo(message: 'Something went wrong.'),
);
```

`GenerationGuard` identifies stale asynchronous work. Start a generation before
the work, and apply the result only if no newer generation has started:

```dart
final guard = GenerationGuard();

Future<void> load() async {
  final token = guard.next();

  final result = await fetch();

  if (!guard.isCurrent(token)) return;

  apply(result);
}
```
