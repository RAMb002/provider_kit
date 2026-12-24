part of 'async_task.dart';

/// {@template async_state.stream_task.basic_usage}
/// A task that manages data updates through a [Stream].
///
/// `build` provides the stream for the current inputs. The task manages
/// subscription setup, state transitions, refreshes, rebuilds, and the
/// validity of stream events, and publishes states through the owner's
/// `setState`.
///
/// ### Basic Usage
///
/// ```dart
/// final StreamTask<List<Message>> messagesTask = StreamTask<List<Message>>(
///   build: () => repository.watchMessages(roomId: roomId),
///   getState: () => state,
///   setState: (AsyncState<List<Message>> next) => state = next,
/// );
///
/// await messagesTask.refresh();
///
/// messagesTask.dispose();
/// ```
/// {@endtemplate}
///
/// {@template async_state.stream_task.reusable_tasks}
/// ### Reusable tasks
///
/// Extend [StreamTask] to reuse the same task in several features. Pass the
/// task's inputs as constructor parameters and override [build]:
///
/// ```dart
/// class MessagesTask extends StreamTask<List<Message>> {
///   MessagesTask({
///     required this.repository,
///     required this.roomId,
///     required super.getState,
///     required super.setState,
///   });
///
///   final MessageRepository repository;
///   final String roomId;
///
///   @override
///   Stream<List<Message>> build() => repository.watchMessages(roomId: roomId);
/// }
/// ```
/// {@endtemplate}
///
/// {@template async_state.stream_task.default_behaviour}
/// ### Default behavior
///
/// The task listens to the stream returned by `build` and publishes its
/// events automatically:
///
/// - An emitted value becomes [AsyncData], including an empty collection.
/// - A stream error transitions to [AsyncError] when no existing data or error
///   state needs to be preserved. Otherwise, the error is reported to
///   `onError` without replacing the current state.
/// - Data emitted after an error becomes the new [AsyncData].
/// - When the stream completes, the current state is preserved. A stream that
///   completes without emitting data or errors leaves the state unchanged.
///
/// States published through [publish] from within `build` are protected
/// against outdated generations. However, implementations should generally
/// return a stream rather than publish states directly to deliver stream
/// events.
/// {@endtemplate}
///
/// {@template async_state.stream_task.about}
/// ### Rebuilding
///
/// Call [rebuild] when inputs that determine the stream change. It invalidates
/// the current generation immediately and schedules a replacement subscription.
///
/// Multiple requests made before the replacement starts are coalesced into one
/// operation using the latest inputs.
///
/// The previous subscription is cancelled before the replacement stream is
/// created and subscribed to. The task waits for the subscription's
/// cancellation cleanup to complete before establishing the replacement.
///
/// If a build is superseded while a caller is awaiting [rebuild], the returned
/// future follows the replacement rather than waiting for outdated setup work
/// to finish. Errors from outdated operations are ignored; an error from the
/// latest relevant operation is propagated with its original stack trace.
///
/// Events and published states from outdated builds cannot change the
/// owner's state.
///
/// ### Refreshing
///
/// [refresh] restarts the subscription using the current inputs. Existing data
/// remains visible while the replacement subscription is established.
///
/// If a valid setup operation is already running, refresh joins that operation.
/// If it becomes outdated while waiting, refresh follows the replacement.
///
/// Setup failures are propagated to callers that await [refresh]. Errors emitted
/// by the stream are handled through the error policy and `onError`, and cannot
/// be propagated through the future returned by [refresh].
///
/// ### Invalidating the current build
///
/// Call [invalidate] when the current build and its subscription should be
/// invalidated without starting a replacement.
///
/// ```dart
/// messagesTask.invalidate();
/// ```
///
/// This invalidates pending or running build operations and cancels the active
/// stream subscription. Subsequent events from the invalidated subscription and
/// states published from its build are ignored.
///
/// The owner's current state is left unchanged. Any operations waiting for the
/// invalidated build complete normally; they do not wait for a replacement
/// operation to start.
///
/// Subscription cancellation may still be completing when invalidation returns.
/// A later [refresh] or [rebuild] waits for that cleanup to finish before
/// establishing a new subscription. Failures while cancelling a subscription
/// are reported to the current [Zone].
///
/// Invalidating a build does not automatically start another one. Call
/// [refresh] or [rebuild] when a new subscription is needed.
/// {@endtemplate}
///
/// {@macro async_state.async_task.ownership}
///
/// {@macro async_state.async_task.constructor_options}
///
/// {@macro async_state.async_task.error_handling}
///
/// {@macro async_state.async_task.outdated_work}
class StreamTask<T> extends _AsyncTaskEngine<T> {
  /// {@macro async_state.stream_task.basic_usage}
  /// {@macro async_state.async_task.constructor_options}
  /// {@macro async_state.stream_task.default_behaviour}
  StreamTask({
    this._build,
    required super.getState,
    required super.setState,
    super.onError,
    super.loadingMessage,
  });

  /// The `build` callback passed to the constructor, if any.
  final Stream<T> Function()? _build;

  /// Builds the stream for the current inputs.
  ///
  /// By default, calls the `build` callback passed to the constructor.
  /// Subclasses can override this method instead of passing a callback. When
  /// the inputs change, call [rebuild] to replace the current subscription.
  ///
  /// Return a stream rather than publishing states to deliver stream events.
  /// States published through [publish] from within this method, including
  /// from an `async*` body, are protected against outdated builds.
  ///
  /// The task calls this method; don't call it directly.
  ///
  /// Throws an [UnimplementedError] when no callback was passed and the
  /// method is not overridden. The failure is handled like any other setup
  /// failure.
  @visibleForOverriding
  Stream<T> build() {
    final Stream<T> Function()? build = _build;
    if (build == null) throw _missingBuild(runtimeType);

    return build();
  }

  StreamSubscription<T>? _subscription;

  /// Completes when [_subscription] delivers its first event, ends, or is
  /// detached.
  Completer<void>? _firstEvent;

  /// Tracks cancellation of the previous stream subscription.
  ///
  /// A new subscription waits until the previous subscription's cleanup
  /// has completed.
  Future<void> _subscriptionCancellation = Future<void>.value();

  @override
  Future<void> _execute(int token, AsyncBuildReason reason) async {
    if (!_isCurrent(token)) return;

    try {
      // Detach the old subscription before notifying the owner. Its events
      // are already stale because the manager has issued a new generation.
      final StreamSubscription<T>? previousSubscription = _detachSubscription();

      _prepareBuild(token, reason);

      // Always cancel the old subscription, even if the owner requested
      // another rebuild or disposed this task during the state change.
      await _cancelSubscription(previousSubscription);

      if (!_isCurrent(token)) return;

      // Both stream creation and listening happen inside the build.
      //
      // This matters for async* generators: their bodies execute as the
      // stream is listened to, and may publish states after an await.
      await _runInBuild(token, () async {
        final Stream<T> stream = build();

        // build() can synchronously trigger another rebuild or disposal.
        if (!_isCurrent(token)) return;

        await _subscribe(stream, token);
      });
    } catch (error, stackTrace) {
      _handleBuildFailure(token, error, stackTrace);
    }
  }

  Future<void> _subscribe(Stream<T> stream, int token) async {
    final Completer<void> done = Completer<void>();
    final Completer<void> firstEvent = Completer<void>();

    final StreamSubscription<T> subscription = stream.listen(
      (T data) {
        try {
          _publishEvent(token, data);
        } finally {
          _completeOnce(firstEvent);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        try {
          _handleFailure(token, error, stackTrace);
        } finally {
          _completeOnce(firstEvent);
        }
      },
      onDone: () {
        done.complete();
        _handleDone(token);
        _completeOnce(firstEvent);
      },
    );

    // Synchronous streams may emit data, errors, or completion before
    // listen() returns. Their callbacks can also trigger rebuild or disposal.
    if (!_isCurrent(token)) {
      await _cancelSubscription(subscription);
      return;
    }

    // A synchronous stream may already have completed during listen().
    if (done.isCompleted) return;

    _subscription = subscription;
    _firstEvent = firstEvent;

    _host?.onStreamStarted(
      Future.any(<Future<void>>[
        done.future,
        _buildManager.whenOutdated(token),
      ]),
    );
  }

  /// Publishes [data], and handles an error thrown by the owner as a failure
  /// of the build for [token].
  void _publishEvent(int token, T data) {
    try {
      _publish(token, AsyncData<T>(data));
    } catch (error, stackTrace) {
      if (_isCurrent(token) && _canReportFailure) {
        _handleFailure(token, error, stackTrace);
      } else {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
  }

  /// Whether a failure reaches `onError` or becomes the state.
  bool get _canReportFailure {
    final AsyncState<T> state = _getState();
    return _onError != null || !(state.isData || state.isError);
  }

  /// Also waits for the first event of a subscription that has none yet.
  @override
  Future<void>? _currentLoad() {
    final Completer<void>? firstEvent = _firstEvent;
    final bool isWaiting = firstEvent != null && !firstEvent.isCompleted;

    return super._currentLoad() ?? (isWaiting ? firstEvent.future : null);
  }

  /// Releases a completed subscription. The current state is preserved.
  void _handleDone(int token) {
    if (_isCurrent(token)) _subscription = null;
  }

  @override
  void _releaseBuildResources() {
    _cancelSubscription(_detachSubscription()).ignore();
  }

  StreamSubscription<T>? _detachSubscription() {
    final StreamSubscription<T>? subscription = _subscription;
    _subscription = null;

    final Completer<void>? firstEvent = _firstEvent;
    _firstEvent = null;
    if (firstEvent != null) _completeOnce(firstEvent);

    return subscription;
  }

  /// Cancels [subscription], or returns the latest pending cancellation when
  /// there is nothing to cancel.
  Future<void> _cancelSubscription(StreamSubscription<T>? subscription) {
    if (subscription == null) return _subscriptionCancellation;

    return _subscriptionCancellation = _cancelSubscriptionSafely(subscription);
  }

  Future<void> _cancelSubscriptionSafely(
    StreamSubscription<T> subscription,
  ) async {
    try {
      await subscription.cancel();
    } catch (error, stackTrace) {
      Zone.current.handleUncaughtError(error, stackTrace);
    }
  }
}

/// Completes [completer] unless it is already completed.
void _completeOnce(Completer<void> completer) {
  if (!completer.isCompleted) completer.complete();
}
