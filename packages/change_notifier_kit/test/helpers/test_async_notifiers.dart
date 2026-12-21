import 'package:change_notifier_kit/change_notifier_kit.dart';

/// A [FutureNotifier] whose build runs [load], recording every build and
/// every error that reaches [onError].
class TestFutureNotifier<T> extends FutureNotifier<T> {
  TestFutureNotifier(
    this.load, {
    super.initialState,
    super.startInitialBuild,
    super.loadingMessage,
  });

  Future<T> Function() load;
  int builds = 0;
  final List<Object> hookErrors = <Object>[];

  @override
  Future<T> build() {
    builds++;
    return load();
  }

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    hookErrors.add(error);
  }
}

/// A [StreamNotifier] whose build runs [open], recording every build and
/// every error that reaches [onError].
class TestStreamNotifier<T> extends StreamNotifier<T> {
  TestStreamNotifier(
    this.open, {
    super.initialState,
    super.startInitialBuild,
    super.loadingMessage,
  });

  Stream<T> Function() open;
  int builds = 0;
  final List<Object> hookErrors = <Object>[];

  @override
  Stream<T> build() {
    builds++;
    return open();
  }

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    hookErrors.add(error);
  }
}
