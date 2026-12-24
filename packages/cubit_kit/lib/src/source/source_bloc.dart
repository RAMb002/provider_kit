import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:cubit_kit/src/source/bloc_source_mixin.dart';
import 'package:cubit_kit/src/source/internal/bloc_resources_mixin.dart';
import 'package:cubit_kit/src/source/internal/event_task_link.dart';
import 'package:cubit_kit/src/source/internal/event_tasks.dart';
import 'package:cubit_kit/src/source/internal/state_part.dart';
import 'package:cubit_kit/src/source/internal/task_error_callback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meta/meta.dart';
import 'package:mutations/mutations.dart';
import 'package:state_core/state_core.dart' show ResourceOwner;

/// A [Bloc] that the state widgets can listen to, and that creates and
/// disposes its own resources.
///
/// It works like any [Bloc], and adds [futureTask], [streamTask], [mutation],
/// and [mutationGroup]. Everything they create is disposed when the Bloc
/// closes:
///
/// ```dart
/// class TodosBloc extends SourceBloc<TodosEvent, TodosState> {
///   TodosBloc(this.repository) : super(const TodosState()) {
///     on<TodosRequested>((event, emit) => todosTask.refresh());
///     on<TodosFilterChanged>((event, emit) {
///       emit(state.copyWith(filter: event.filter));
///       return todosTask.rebuild();
///     });
///   }
///
///   final TodoRepository repository;
///
///   late final FutureTask<List<Todo>> todosTask = futureTask(
///     build: () => repository.fetchTodos(state.filter),
///     loadEvent: const TodosRequested(),
///     select: (state) => state.todos,
///     update: (state, todos) => state.copyWith(todos: todos),
///   );
/// }
/// ```
///
/// Every state is still emitted in an event handler, so transitions,
/// `Bloc.observer`, and event transformers work as usual.
///
/// To dispose something you create yourself, such as a subscription, call
/// `disposeWith(this)` on it.
abstract class SourceBloc<Event, State> extends Bloc<Event, State>
    with BlocSourceMixin<State>, BlocResourcesMixin<State> {
  /// Creates a Bloc that starts with the given state.
  SourceBloc(super.initialState);

  late final EventTasks<State> _tasks = EventTasks(addError);

  /// Read when this is created, as [Bloc] does.
  final EventTransformer<dynamic> _defaultTransformer = Bloc.transformer;

  /// Owns the mutations, which last until the closing Bloc has handled the
  /// events that it had already received.
  late final ResourceOwner _mutationOwner = ResourceOwner();

  /// Registers the handler of the events of type [E], like in every [Bloc].
  ///
  /// The handler stays open until the loads that it started are done, even
  /// when it doesn't await them. A [transformer] therefore applies to the
  /// whole load.
  @override
  void on<E extends Event>(
    EventHandler<E, State> handler, {
    EventTransformer<E>? transformer,
  }) {
    super.on<E>(
      (event, emit) => _tasks.handle(event, emit, () => handler(event, emit)),
      transformer: (events, mapper) {
        final Stream<E> delivered = events.map(_tasks.deliver);
        if (transformer != null) return transformer(delivered, mapper);

        return _defaultTransformer(
          delivered,
          (event) => mapper(event as E),
        ).cast<E>();
      },
    );
  }

  /// Creates a [FutureTask] that loads one part of the state, and is disposed
  /// when this closes.
  ///
  /// {@template cubit_kit.source_bloc.task}
  /// Call the task in event handlers. Its states are emitted in the handler
  /// that loads it, and the handler stays open until the load is done:
  ///
  /// ```dart
  /// on<TodosRequested>((event, emit) => todosTask.refresh());
  /// ```
  ///
  /// - [loadEvent] is added when something outside a handler asks for a load,
  ///   such as a retry button or a `RefreshIndicator`. Its handler must call
  ///   the task's `refresh()`.
  /// - [select] and [update] read and replace the part of the state that the
  ///   task loads. Leave both out when the whole state is the [AsyncState].
  /// - [loadingMessage] is the message of the loading states it emits.
  /// - [startInitialBuild] adds [loadEvent] right after the task is created.
  ///   A `late final` field creates its task on first use, so add the event
  ///   where the Bloc is created instead:
  ///   `TodosBloc()..add(const TodosRequested())`.
  /// - Every failed load is passed to [addError], and then to [onError].
  ///
  /// Throws an [ArgumentError] when only one of [select] and [update] is
  /// passed, or when both are left out although the state isn't the
  /// [AsyncState].
  /// {@endtemplate}
  @protected
  FutureTask<T> futureTask<T>({
    required Future<T> Function() build,
    required Event loadEvent,
    AsyncState<T> Function(State state)? select,
    State Function(State state, AsyncState<T> next)? update,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
    bool startInitialBuild = false,
  }) {
    final StatePart<State, T> part = StatePart(select: select, update: update);
    final EventTaskLink<State> link = _createLink(loadEvent);
    final FutureTask<T> task = FutureTask<T>(
      build: build,
      getState: () => part.read(state),
      setState: (next) => link.emit(() => part.write(state, next)),
      onError: _reportErrors(link, onError),
      loadingMessage: loadingMessage,
      startInitialBuild: false,
    );
    _connect(link, task, startInitialBuild: startInitialBuild);

    return task;
  }

  /// Creates a [StreamTask] that loads one part of the state, and is disposed
  /// when this closes.
  ///
  /// It works like [futureTask], with a [build] that returns a [Stream]. The
  /// handler that loads it stays open until the stream ends or is replaced,
  /// so don't use a `sequential` or `droppable` transformer for its event.
  ///
  /// {@macro cubit_kit.source_bloc.task}
  @protected
  StreamTask<T> streamTask<T>({
    required Stream<T> Function() build,
    required Event loadEvent,
    AsyncState<T> Function(State state)? select,
    State Function(State state, AsyncState<T> next)? update,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
    bool startInitialBuild = false,
  }) {
    final StatePart<State, T> part = StatePart(select: select, update: update);
    final EventTaskLink<State> link = _createLink(loadEvent);
    final StreamTask<T> task = StreamTask<T>(
      build: build,
      getState: () => part.read(state),
      setState: (next) => link.emit(() => part.write(state, next)),
      onError: _reportErrors(link, onError),
      loadingMessage: loadingMessage,
      startInitialBuild: false,
    );
    _connect(link, task, startInitialBuild: startInitialBuild);

    return task;
  }

  EventTaskLink<State> _createLink(Event loadEvent) {
    return EventTaskLink(
      _tasks.zone,
      loadEvent: loadEvent,
      addLoadEvent: () => add(loadEvent),
    );
  }

  TaskErrorCallback _reportErrors(
    EventTaskLink<State> link,
    TaskErrorCallback? onError,
  ) {
    final TaskErrorCallback report = reportTaskErrors(addError, onError);

    return (error, stackTrace) {
      link.onLoadFailed(error);
      report(error, stackTrace);
    };
  }

  void _connect(
    EventTaskLink<State> link,
    AsyncTask<Object?> task, {
    required bool startInitialBuild,
  }) {
    link.connect(task);
    _tasks.add(link);

    if (startInitialBuild) {
      scheduleMicrotask(() {
        if (!task.isDisposed) link.addLoadEvent();
      });
    }
  }

  /// Creates a [Mutation] that is disposed when this closes.
  ///
  /// ```dart
  /// late final Mutation<void> addMutation = mutation();
  ///
  /// on<TodoAdded>((event, emit) async {
  ///   final MutationResult<void> result = await addMutation.run(
  ///     () => repository.add(event.todo),
  ///   );
  ///   if (result is MutationSucceeded<void>) {
  ///     emit(state.copyWith(isSaved: true));
  ///   }
  /// });
  /// ```
  ///
  /// {@macro cubit_kit.source_cubit.mutation}
  @protected
  Mutation<T> mutation<T>({MutationConcurrency? concurrency}) {
    return _mutationOwner.own(
      Mutation<T>(concurrency: concurrency),
      onDispose: (mutation) => mutation.dispose(),
    );
  }

  /// Creates a [MutationGroup] that is disposed when this closes.
  ///
  /// Use it when the same operation runs for several items, and each needs a
  /// state of its own:
  ///
  /// ```dart
  /// late final MutationGroup<void> deleteMutations = mutationGroup();
  ///
  /// on<TodoDeleted>((event, emit) async {
  ///   await deleteMutations(event.id).run(() => repository.delete(event.id));
  /// });
  /// ```
  ///
  /// {@macro cubit_kit.source_cubit.mutation_group}
  @protected
  MutationGroup<T> mutationGroup<T>({
    Set<KeepAliveState> keepAliveStates = const {},
    MutationConcurrency? concurrency,
  }) {
    return _mutationOwner.own(
      MutationGroup<T>(
        keepAliveStates: keepAliveStates,
        concurrency: concurrency,
      ),
      onDispose: (group) => group.dispose(),
    );
  }

  /// Disposes every resource, then closes.
  ///
  /// Like every [Bloc], it still handles the events that were added before.
  /// Its mutations are therefore disposed last.
  ///
  /// It still closes when a resource throws. The returned future then fails
  /// with that error.
  @override
  @mustCallSuper
  Future<void> close() async {
    _tasks.dispose();
    try {
      await super.close();
    } finally {
      _mutationOwner.dispose();
    }
  }
}
