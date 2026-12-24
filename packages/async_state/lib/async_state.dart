/// Framework-independent asynchronous state models and execution tasks.
///
/// - `AsyncState` and its variants describe an asynchronous resource, and
///   `mapData` derives one state from another.
/// - `combine` and `combineInto` combine several states into one.
/// - `FutureTask` and `StreamTask` run your asynchronous work and update an
///   `AsyncState` with the result.
/// - `whenOutdated` cancels work in `build` once it is outdated, and
///   `AsyncTaskToken` detects outdated work outside `build`.
/// - `AsyncOperations` lets other code reload a task's state, and
///   `AsyncOperations.combine` reloads several together.
library;

export 'package:state_core/state_core.dart' show ErrorInfo, ErrorInfoMapper;

export 'src/state/index.dart';
export 'src/task/index.dart';
