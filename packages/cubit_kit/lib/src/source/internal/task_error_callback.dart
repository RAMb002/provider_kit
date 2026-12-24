import 'package:meta/meta.dart';

/// Receives a failed load of a task.
@internal
typedef TaskErrorCallback = void Function(Object error, StackTrace stackTrace);

/// The `onError` of a task owned by a Cubit or a Bloc: calls [addError], then
/// the task's own [onError].
///
/// [onError] also runs when [addError] throws.
@internal
TaskErrorCallback reportTaskErrors(
  TaskErrorCallback addError,
  TaskErrorCallback? onError,
) {
  if (onError == null) return addError;

  return (error, stackTrace) {
    try {
      addError(error, stackTrace);
    } finally {
      onError(error, stackTrace);
    }
  };
}
