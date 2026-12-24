part of 'async_cubit.dart';

/// A Cubit that loads its [AsyncState] from a [Stream].
///
/// Override [build] to return the stream. Each event becomes [AsyncData], and
/// each error an [AsyncError] when there is no data yet:
///
/// ```dart
/// class MessagesCubit extends StreamCubit<List<Message>> {
///   MessagesCubit(this.chat);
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
/// See [AsyncCubit] for how builds, refreshes, and failures work.
abstract class StreamCubit<T> extends AsyncCubit<T> {
  /// Creates a Cubit that starts its first build in a microtask.
  ///
  /// - [initialState] defaults to [AsyncLoading] with [loadingMessage], or
  ///   [AsyncInitial] when [startInitialBuild] is `false`.
  /// - [startInitialBuild] set to `false` waits for [refresh] or [rebuild].
  /// - [loadingMessage] is the message of the loading state builds show.
  StreamCubit({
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
  _CubitTask<T> _createTask(bool startInitialBuild) {
    return _StreamCubitTask<T>(this, startInitialBuild: startInitialBuild);
  }
}
