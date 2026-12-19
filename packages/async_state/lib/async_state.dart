/// Framework-independent asynchronous state models and execution tasks.
///
/// - `AsyncState` and its variants describe an asynchronous resource.
/// - `FutureTask` and `StreamTask` execute work and publish `AsyncState`
///   transitions to the owner of that state.
library;

export 'package:state_core/state_core.dart' show ErrorInfo, ErrorInfoMapper;

export 'src/state/index.dart';
export 'src/task/index.dart';
