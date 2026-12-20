import 'package:state_core/state_core.dart';

void main() {
  ErrorInfo mapper(Object error, StackTrace stackTrace) {
    return const ErrorInfo(message: 'Something went wrong.', code: 'unknown');
  }

  final ErrorInfo info = resolveErrorInfo(
    StateError('boom'),
    StackTrace.current,
    mapper: mapper,
  );

  print(info);
}
