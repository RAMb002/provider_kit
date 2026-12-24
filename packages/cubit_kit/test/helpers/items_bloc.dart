import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Returns a short text for [state].
String show(AsyncState<Object?> state) {
  return switch (state) {
    AsyncInitial() => 'initial',
    AsyncLoading(message: null) => 'loading',
    AsyncLoading(:final String? message) => 'loading $message',
    AsyncData(:final Object? data) => 'data $data',
    AsyncError(:final Object error) => 'error $error',
  };
}

/// A state with a part that a [FutureTask] loads, one that a [StreamTask]
/// loads, and one that no task touches.
final class ItemsState {
  const ItemsState({
    this.filter = 'all',
    this.items = const AsyncInitial(),
    this.live = const AsyncInitial(),
  });

  final String filter;
  final AsyncState<String> items;
  final AsyncState<int> live;

  ItemsState copyWith({
    String? filter,
    AsyncState<String>? items,
    AsyncState<int>? live,
  }) {
    return ItemsState(
      filter: filter ?? this.filter,
      items: items ?? this.items,
      live: live ?? this.live,
    );
  }
}

sealed class ItemsEvent {
  const ItemsEvent();

  @override
  String toString() => '$runtimeType';
}

/// Loads the items. It is the load event of their task.
final class ItemsRequested extends ItemsEvent {
  const ItemsRequested();
}

/// Changes the filter, and rebuilds the items for it.
final class FilterChanged extends ItemsEvent {
  const FilterChanged(this.filter);

  final String filter;
}

/// Opens the live stream. It is the load event of its task.
final class LiveRequested extends ItemsEvent {
  const LiveRequested();
}

/// Runs [body] as its handler.
final class Handled extends ItemsEvent {
  const Handled(this.body);

  final FutureOr<void> Function(Emitter<ItemsState> emit) body;
}

/// A Bloc whose loads the test completes, and which records what happens.
class ItemsBloc extends SourceBloc<ItemsEvent, ItemsState> {
  ItemsBloc({
    ItemsState initialState = const ItemsState(),
    this.loadingMessage,
    EventTransformer<ItemsRequested>? onItemsRequested,
    EventTransformer<FilterChanged>? onFilterChanged,
    EventTransformer<LiveRequested>? onLiveRequested,
    EventTransformer<Handled>? onHandled,
  }) : super(initialState) {
    on<ItemsRequested>((event, emit) async {
      await beforeLoad?.call();
      if (!isSkipped) await itemsTask.refresh();
    }, transformer: onItemsRequested);
    on<FilterChanged>((event, emit) {
      emit(state.copyWith(filter: event.filter));
      itemsTask.rebuild();
    }, transformer: onFilterChanged);
    on<LiveRequested>(
      (event, emit) => liveTask.refresh(),
      transformer: onLiveRequested,
    );
    on<Handled>((event, emit) => event.body(emit), transformer: onHandled);
  }

  final String? loadingMessage;

  /// Awaited in the handler of [ItemsRequested] before it loads.
  Future<void> Function()? beforeLoad;

  /// Whether the handler of [ItemsRequested] doesn't load.
  bool isSkipped = false;

  /// Builds the items. By default, every build waits in [loads].
  Future<String> Function()? load;

  /// Opens the live stream. By default, every stream is one of [streams].
  Stream<int> Function()? open;

  /// The error that the `update` of [itemsTask] throws.
  Object? updateError;

  /// The filter and the result of every build of [itemsTask], in order.
  final List<({String filter, Completer<String> result})> loads = [];

  /// The streams that [liveTask] listened to, in order.
  final List<StreamController<int>> streams = [];

  /// The event and the changed part of every transition.
  final List<String> transitions = [];

  /// The states that no handler emitted.
  final List<ItemsState> emittedOutside = [];

  /// The events that were added, and those whose handler is done.
  final List<ItemsEvent> added = [];
  final List<ItemsEvent> done = [];

  /// The errors passed to [onError], and to the `onError` of the tasks.
  final List<Object> errors = [];
  final List<Object> taskErrors = [];

  bool _isTransition = false;

  late final FutureTask<String> itemsTask = futureTask(
    build: () {
      final Future<String> Function()? load = this.load;
      if (load != null) return load();

      final Completer<String> result = Completer();
      loads.add((filter: state.filter, result: result));
      return result.future;
    },
    loadEvent: const ItemsRequested(),
    select: (state) => state.items,
    update: (state, items) {
      if (updateError case final Object error) throw error;
      return state.copyWith(items: items);
    },
    onError: (error, stackTrace) => taskErrors.add(error),
    loadingMessage: loadingMessage,
  );

  late final StreamTask<int> liveTask = streamTask(
    build: () {
      final Stream<int> Function()? open = this.open;
      if (open != null) return open();

      final StreamController<int> stream = StreamController();
      addTearDown(() => unawaited(stream.close()));
      streams.add(stream);
      return stream.stream;
    },
    loadEvent: const LiveRequested(),
    select: (state) => state.live,
    update: (state, live) => state.copyWith(live: live),
    onError: (error, stackTrace) => taskErrors.add(error),
  );

  /// Runs [body] in an event handler.
  void handle(FutureOr<void> Function(Emitter<ItemsState> emit) body) {
    add(Handled(body));
  }

  /// Completes the latest build of [itemsTask] with [data].
  void completeLoad(String data) => loads.last.result.complete(data);

  /// Fails the latest build of [itemsTask] with [error].
  void failLoad(Object error) => loads.last.result.completeError(error);

  /// Forgets what was recorded so far.
  void clearRecords() {
    for (final List<Object> records in [transitions, added, done, errors]) {
      records.clear();
    }
    taskErrors.clear();
  }

  @override
  void onEvent(ItemsEvent event) {
    super.onEvent(event);
    added.add(event);
  }

  @override
  void onTransition(Transition<ItemsEvent, ItemsState> transition) {
    super.onTransition(transition);
    _isTransition = true;

    final ItemsState previous = transition.currentState;
    final ItemsState next = transition.nextState;
    final String changes = [
      if (next.filter != previous.filter) next.filter,
      if (next.items != previous.items) show(next.items),
      if (next.live != previous.live) show(next.live),
    ].join(', ');
    transitions.add('${transition.event}: $changes');
  }

  @override
  void onChange(Change<ItemsState> change) {
    super.onChange(change);
    if (!_isTransition) emittedOutside.add(change.nextState);
    _isTransition = false;
  }

  @override
  void onDone(ItemsEvent event, [Object? error, StackTrace? stackTrace]) {
    super.onDone(event, error, stackTrace);
    done.add(event);
  }

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    errors.add(error);
  }
}

/// Closes [bloc] after the test, and checks that handlers emitted every state.
ItemsBloc closeAfterTest(ItemsBloc bloc) {
  addTearDown(() async {
    await bloc.close();
    expect(bloc.emittedOutside, isEmpty);
  });

  return bloc;
}

/// Loads the items of [bloc] as [data], and forgets what was recorded.
Future<ItemsBloc> withItems(ItemsBloc bloc, {String data = 'first'}) async {
  closeAfterTest(bloc).add(const ItemsRequested());
  await pumpEventQueue();
  bloc.completeLoad(data);
  await pumpEventQueue();
  bloc.clearRecords();

  return bloc;
}
