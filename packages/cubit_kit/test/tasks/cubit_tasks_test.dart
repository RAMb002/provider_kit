import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/recording_observer.dart';
import '../helpers/uncaught_errors.dart';

typedef _ShopState = ({
  String category,
  AsyncState<List<String>> products,
  AsyncState<int> visitors,
});

/// One state with two parts that tasks load.
class _ShopCubit extends SourceCubit<_ShopState> {
  _ShopCubit({
    required this.load,
    Stream<int>? visitors,
    this.failToReport = false,
  }) : _visitors = visitors ?? const Stream.empty(),
       super((
         category: 'all',
         products: const AsyncLoading(),
         visitors: const AsyncLoading(),
       )) {
    productsTask.refresh();
    visitorsTask.refresh();
  }

  Future<List<String>> Function(String category) load;
  final Stream<int> _visitors;
  final bool failToReport;

  int builds = 0;
  final List<String> errors = [];

  late final FutureTask<List<String>> productsTask = futureTask(
    build: () {
      builds++;
      return load(state.category);
    },
    getState: () => state.products,
    setState: (products) => emit((
      category: state.category,
      products: products,
      visitors: state.visitors,
    )),
    onError: (error, stackTrace) => errors.add('task $error'),
    loadingMessage: 'Loading',
  );

  late final StreamTask<int> visitorsTask = streamTask(
    build: () => _visitors,
    getState: () => state.visitors,
    setState: (visitors) => emit((
      category: state.category,
      products: state.products,
      visitors: visitors,
    )),
    onError: (error, stackTrace) => errors.add('task $error'),
    loadingMessage: 'Counting',
  );

  void selectCategory(String category) {
    emit((
      category: category,
      products: state.products,
      visitors: state.visitors,
    ));
    productsTask.rebuild();
  }

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    errors.add('cubit $error');
    if (failToReport) throw StateError('hook failed');
  }
}

/// Creates its tasks without touching them.
class _LazyCubit extends SourceCubit<AsyncState<int>> {
  _LazyCubit() : super(const AsyncInitial());

  int builds = 0;

  late final FutureTask<int> task = futureTask(
    build: () async => ++builds,
    getState: () => state,
    setState: emit,
  );

  late final StreamTask<int> liveTask = streamTask(
    build: () => Stream.value(++builds),
    getState: () => state,
    setState: emit,
  );
}

/// Starts a task in its constructor.
class _EagerCubit extends _LazyCubit {
  _EagerCubit() {
    task.startBuild();
  }
}

void main() {
  group('A task of a Cubit', () {
    test('loads its part of the state, and keeps the others', () async {
      final Completer<List<String>> products = Completer();
      final StreamController<int> visitors = StreamController();
      addTearDown(visitors.close);
      final _ShopCubit cubit = _ShopCubit(
        load: (_) => products.future,
        visitors: visitors.stream,
      );
      addTearDown(cubit.close);
      await pumpEventQueue();

      visitors.add(3);
      await pumpEventQueue();
      expect(cubit.state.visitors, const AsyncData<int>(3));
      expect(cubit.state.products.isLoading, isTrue);

      products.complete(['apple']);
      await pumpEventQueue();
      expect(cubit.state.products.data, ['apple']);
      expect(cubit.state.visitors, const AsyncData<int>(3));
    });

    test('loads once when the constructor refreshes a late field', () async {
      final _ShopCubit cubit = _ShopCubit(load: (_) async => ['apple']);
      addTearDown(cubit.close);

      await pumpEventQueue();

      expect(cubit.builds, 1);
      expect(cubit.state.products.data, ['apple']);
    });

    test('loads once when the constructor starts a late field', () async {
      final _EagerCubit cubit = _EagerCubit();
      addTearDown(cubit.close);
      expect(cubit.builds, 0);

      await pumpEventQueue();

      expect(cubit.builds, 1);
      expect(cubit.state, const AsyncData<int>(1));
    });

    final Map<String, AsyncTask<int> Function(_LazyCubit cubit)> lateFields = {
      'FutureTask': (cubit) => cubit.task,
      'StreamTask': (cubit) => cubit.liveTask,
    };

    for (final MapEntry(key: String type, value: read) in lateFields.entries) {
      test('a $type loads once with startBuild', () async {
        final _LazyCubit cubit = _LazyCubit();
        addTearDown(cubit.close);

        read(cubit).startBuild();
        await pumpEventQueue();
        read(cubit).startBuild();
        await pumpEventQueue();

        expect(cubit.builds, 1);
        expect(cubit.state, const AsyncData<int>(1));
      });

      test('reading a late $type loads nothing until refresh', () async {
        final _LazyCubit cubit = _LazyCubit();
        addTearDown(cubit.close);

        final AsyncTask<int> task = read(cubit);
        await pumpEventQueue();
        expect(cubit.builds, 0);

        await task.refresh();
        await pumpEventQueue();
        expect(cubit.state, const AsyncData<int>(1));
      });
    }

    test('rebuild uses the changed input, and drops the old result', () async {
      final Completer<List<String>> all = Completer();
      final _ShopCubit cubit = _ShopCubit(load: (_) => all.future);
      addTearDown(cubit.close);
      await pumpEventQueue();

      cubit
        ..load = ((category) async => [category])
        ..selectCategory('fruit');
      all.complete(['everything']);
      await pumpEventQueue();

      expect(cubit.state.products.data, ['fruit']);
    });

    test('shows its loading message', () async {
      final _ShopCubit cubit = _ShopCubit(load: (_) async => ['apple']);
      addTearDown(cubit.close);
      final List<AsyncState<Object?>> loading = [];
      cubit.stream.listen((state) {
        if (state.products.isLoading) loading.add(state.products);
      });
      await pumpEventQueue();

      cubit.productsTask.rebuild();
      await pumpEventQueue();

      expect(loading, isNotEmpty);
      expect(
        loading,
        everyElement(const AsyncLoading<List<String>>('Loading')),
      );
    });

    test('of a stream shows its loading message too', () async {
      final _ShopCubit cubit = _ShopCubit(load: (_) async => ['apple']);
      addTearDown(cubit.close);

      await pumpEventQueue();

      expect(cubit.state.visitors, const AsyncLoading<int>('Counting'));
    });
  });

  group('A failed load', () {
    test('is passed to onError of the Cubit, then of the task', () async {
      final RecordingObserver observer = recordObserver();
      final _ShopCubit cubit = _ShopCubit(load: (_) async => throw 'offline');
      addTearDown(cubit.close);
      await pumpEventQueue();

      expect(cubit.state.products.isError, isTrue);
      expect(cubit.errors, ['cubit offline', 'task offline']);
      expect(observer.errors, ['offline']);
    });

    test('is reported again when a refresh keeps the data', () async {
      final _ShopCubit cubit = _ShopCubit(load: (_) async => ['apple']);
      addTearDown(cubit.close);
      await pumpEventQueue();
      cubit.load = (_) async => throw 'offline';

      await expectLater(cubit.productsTask.refresh(), throwsA('offline'));

      expect(cubit.state.products.data, ['apple']);
      expect(cubit.errors, ['cubit offline', 'task offline']);
    });

    test('of a stream is reported too', () async {
      final _ShopCubit cubit = _ShopCubit(
        load: (_) async => [],
        visitors: Stream.error('disconnected'),
      );
      addTearDown(cubit.close);
      await pumpEventQueue();

      expect(cubit.state.visitors.isError, isTrue);
      expect(cubit.errors, ['cubit disconnected', 'task disconnected']);
    });

    test('still reaches the task when onError of the Cubit throws', () async {
      late final _ShopCubit cubit;

      final List<Object> uncaught = await runCatchingUncaught(() async {
        cubit = _ShopCubit(
          load: (_) async => throw 'offline',
          failToReport: true,
        );
        await pumpEventQueue();
      });
      addTearDown(cubit.close);

      expect(cubit.errors, ['cubit offline', 'task offline']);
      expect(uncaught.single, isStateError);
      expect(cubit.state.products.isError, isTrue);
    });

    test('retries', () async {
      final _ShopCubit cubit = _ShopCubit(load: (_) async => throw 'offline');
      addTearDown(cubit.close);
      await pumpEventQueue();

      cubit.load = (_) async => ['apple'];
      (cubit.state.products as AsyncError<List<String>>).onRetry!();
      await pumpEventQueue();

      expect(cubit.state.products.data, ['apple']);
    });
  });

  test('closing during a load drops its result', () async {
    final Completer<List<String>> products = Completer();
    final StreamController<int> visitors = StreamController();
    addTearDown(visitors.close);
    final _ShopCubit cubit = _ShopCubit(
      load: (_) => products.future,
      visitors: visitors.stream,
    );
    await pumpEventQueue();
    final _ShopState before = cubit.state;

    final List<Object> uncaught = await runCatchingUncaught(() async {
      await cubit.close();
      products.complete(['late']);
      await pumpEventQueue();
    });

    expect(cubit.state, before);
    expect(cubit.productsTask.isDisposed, isTrue);
    expect(cubit.visitorsTask.isDisposed, isTrue);
    expect(visitors.hasListener, isFalse);
    expect(uncaught, isEmpty);
  });

  test('disposeWith owns a task class of your own', () async {
    final _LazyCubit cubit = _LazyCubit();
    final _DoublingTask task = _DoublingTask(
      getState: () => cubit.state,
      // A task class of its own publishes through the Cubit's emit.
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      setState: cubit.emit,
    ).disposeWith(cubit)..startBuild();
    await pumpEventQueue();
    expect(cubit.state, const AsyncData<int>(42));

    await cubit.close();
    expect(task.isDisposed, isTrue);
  });
}

class _DoublingTask extends FutureTask<int> {
  _DoublingTask({required super.getState, required super.setState});

  @override
  Future<int> build() async => 21 * 2;
}
