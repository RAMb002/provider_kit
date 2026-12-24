import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';

/// Its whole state is what its task loads.
class _WholeStateBloc extends SourceBloc<String, AsyncState<int>> {
  _WholeStateBloc() : super(const AsyncInitial()) {
    on<String>((event, emit) => task.refresh());
  }

  int builds = 0;

  late final FutureTask<int> task = futureTask(
    build: () async => ++builds,
    loadEvent: 'load',
    loadingMessage: 'numbers',
  );
}

/// Opens a stream as its whole state.
class _WholeStreamBloc extends SourceBloc<String, AsyncState<int>> {
  _WholeStreamBloc() : super(const AsyncInitial()) {
    on<String>((event, emit) => task.refresh());
  }

  late final StreamTask<int> task = streamTask(
    build: () => Stream.fromIterable([1, 2]),
    loadEvent: 'load',
    loadingMessage: 'live',
  );
}

/// Loads as soon as its task is created.
class _EagerBloc extends SourceBloc<ItemsEvent, ItemsState> {
  _EagerBloc() : super(const ItemsState()) {
    on<ItemsRequested>((event, emit) => itemsTask.refresh());
    on<LiveRequested>((event, emit) => liveTask.refresh());
    itemsTask;
    liveTask;
  }

  final List<ItemsEvent> added = [];

  late final FutureTask<String> itemsTask = futureTask(
    build: () async => 'first',
    loadEvent: const ItemsRequested(),
    select: (state) => state.items,
    update: (state, items) => state.copyWith(items: items),
    startInitialBuild: true,
  );

  late final StreamTask<int> liveTask = streamTask(
    build: () => Stream.value(1),
    loadEvent: const LiveRequested(),
    select: (state) => state.live,
    update: (state, live) => state.copyWith(live: live),
    startInitialBuild: true,
  );

  @override
  void onEvent(ItemsEvent event) {
    super.onEvent(event);
    added.add(event);
  }
}

/// Creates tasks with the options of a test.
class _OptionsBloc extends SourceBloc<int, ItemsState> {
  _OptionsBloc() : super(const ItemsState());

  void createFutureTask({
    AsyncState<String> Function(ItemsState state)? select,
    ItemsState Function(ItemsState state, AsyncState<String> next)? update,
  }) {
    futureTask(
      build: () async => 'first',
      loadEvent: 0,
      select: select,
      update: update,
    );
  }

  void createStreamTask({
    AsyncState<int> Function(ItemsState state)? select,
    ItemsState Function(ItemsState state, AsyncState<int> next)? update,
  }) {
    streamTask(
      build: () => Stream.value(1),
      loadEvent: 0,
      select: select,
      update: update,
    );
  }
}

void main() {
  group('A task without select and update', () {
    test('loads the whole state', () async {
      final _WholeStateBloc bloc = _WholeStateBloc()..add('load');
      addTearDown(bloc.close);
      final List<String> states = [];
      bloc.stream.listen((state) => states.add(show(state)));

      await pumpEventQueue();
      await bloc.task.rebuild();

      expect(states, [
        'loading numbers',
        'data 1',
        'loading numbers',
        'data 2',
      ]);
    });

    test('opens a stream as the whole state', () async {
      final _WholeStreamBloc bloc = _WholeStreamBloc()..add('load');
      addTearDown(bloc.close);
      final List<String> states = [];
      bloc.stream.listen((state) => states.add(show(state)));

      await pumpEventQueue();

      expect(states, ['loading live', 'data 1', 'data 2']);
    });

    test('throws when the state is not what it loads', () {
      final _OptionsBloc bloc = _OptionsBloc();
      addTearDown(bloc.close);

      final Matcher throwsUsefulError = throwsA(
        isArgumentError.having(
          (error) => error.message,
          'message',
          startsWith('The state is a ItemsState, not an AsyncState<'),
        ),
      );
      expect(bloc.createFutureTask, throwsUsefulError);
      expect(bloc.createStreamTask, throwsUsefulError);
    });
  });

  test('A task with only select or only update throws', () {
    final _OptionsBloc bloc = _OptionsBloc();
    addTearDown(bloc.close);

    final Matcher throwsUsefulError = throwsA(
      isArgumentError.having(
        (error) => error.message,
        'message',
        'Pass both select and update, or neither of them.',
      ),
    );
    expect(
      () => bloc.createFutureTask(select: (state) => state.items),
      throwsUsefulError,
    );
    expect(
      () => bloc.createStreamTask(
        update: (state, live) => state.copyWith(live: live),
      ),
      throwsUsefulError,
    );
  });

  group('startInitialBuild', () {
    test('adds the load event when the task is created', () async {
      final _EagerBloc bloc = _EagerBloc();
      addTearDown(bloc.close);
      expect(bloc.added, isEmpty);

      await pumpEventQueue();

      expect(bloc.added, [const ItemsRequested(), const LiveRequested()]);
      expect(show(bloc.state.items), 'data first');
      expect(show(bloc.state.live), 'data 1');
    });

    test('adds nothing when the Bloc closes at once', () async {
      final _EagerBloc bloc = _EagerBloc();

      await bloc.close();
      await pumpEventQueue();

      expect(bloc.added, isEmpty);
    });
  });
}
