/// Names that `package:cubit_kit/cubit_kit.dart` must not export.
library;

/// Replaced by `CubitKit.configure` and `CubitKit.resetForTesting`.
void configureAsyncState() {}

void configureMutations() {}

void resetAsyncStateForTesting() {}

void resetMutationsForTesting() {}

/// Internal to this package, or to the packages it re-exports.
abstract final class AsyncTaskHost {}

abstract final class BlocResourcesMixin {}

abstract final class Disposable {}

abstract final class EventTaskLink {}

abstract final class EventTasks {}

abstract final class HandlerRun {}

abstract final class ResourceOwner {}

abstract final class StatePart {}

void abandonAsyncTaskBuild() {}

void attachAsyncTaskHost() {}

void lookUpSource() {}

void reportTaskErrors() {}

/// Exported by flutter_bloc, which an app imports itself.
abstract final class Bloc {}

abstract final class BlocProvider {}

abstract final class Cubit {}
