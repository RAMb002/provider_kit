part of 'async_notifier.dart';

/// A notifier that loads its [AsyncState] from a [Stream].
///
/// Override [build] to return the stream. Each event becomes [AsyncData], and
/// each error an [AsyncError] when there is no data yet:
///
/// ```dart
/// class MessagesNotifier extends StreamNotifier<List<Message>> {
///   MessagesNotifier(this.chat);
///
///   final ChatRepository chat;
///
///   @override
///   Stream<List<Message>> build() => chat.watchMessages();
/// }
/// ```
///
/// Every build cancels the previous subscription first. When the stream
/// ends, the state stays as it is.
///
/// See [AsyncNotifier] for how builds, refreshes, and failures work.
abstract class StreamNotifier<T> extends AsyncNotifier<T> {
  /// Creates a notifier that starts its first build in a microtask.
  ///
  /// - [initialState] defaults to [AsyncLoading] with [loadingMessage], or
  ///   [AsyncInitial] when [startInitialBuild] is `false`.
  /// - [startInitialBuild] set to `false` waits for [refresh] or [rebuild].
  /// - [loadingMessage] is the message of the loading state builds show.
  StreamNotifier({
    super.initialState,
    super.startInitialBuild,
    super.loadingMessage,
  }) : super._();

  /// Creates the stream to listen to.
  ///
  /// Use [whenOutdated] to release resources once the build is outdated.
  @protected
  Stream<T> build();

  @override
  AsyncTask<T> _createTask(bool startInitialBuild) {
    return StreamTask<T>(
      build: build,
      getState: _readState,
      setState: _applyTaskState,
      onError: _reportTaskError,
      loadingMessage: loadingMessage,
      startInitialBuild: startInitialBuild,
    );
  }
}
