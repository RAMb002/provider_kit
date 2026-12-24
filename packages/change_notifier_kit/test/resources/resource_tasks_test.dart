import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef _Filters = ({String query});

typedef _ProductsState = ({
  _Filters filters,
  AsyncState<List<String>> products,
});

/// One state with an async part, loaded by a task the notifier owns.
class _ProductsNotifier extends StateNotifier<_ProductsState>
    with NotifierResourcesMixin {
  _ProductsNotifier(this._load)
    : super((filters: (query: ''), products: const AsyncLoading())) {
    products = futureTask(
      build: _load,
      getState: () => state.products,
      setState: (next) => state = (filters: state.filters, products: next),
    )..startBuild();
  }

  final Future<List<String>> Function() _load;

  late final FutureTask<List<String>> products;

  void search(String query) {
    state = (filters: (query: query), products: state.products);
  }
}

/// Starts one of its `late final` tasks in its constructor.
class _LateNotifier extends StateNotifier<AsyncState<int>>
    with NotifierResourcesMixin {
  _LateNotifier() : super(const AsyncLoading()) {
    started.startBuild();
  }

  int builds = 0;
  int waitingBuilds = 0;

  late final FutureTask<int> started = futureTask(
    build: () async => ++builds,
    getState: () => state,
    setState: (next) => state = next,
  );

  late final FutureTask<int> waiting = futureTask(
    build: () async => ++waitingBuilds,
    getState: () => state,
    setState: (next) => state = next,
  );
}

/// Records the lifecycle calls of the task it's mixed into.
mixin _RecordsLifecycle<T> on AsyncTask<T> {
  final List<String> calls = [];

  @override
  void onInitialize() {
    super.onInitialize();
    calls.add('initialize');
  }

  @override
  void dispose() {
    calls.add('dispose');
    super.dispose();
  }
}

class _RecordingFutureTask<T> = FutureTask<T> with _RecordsLifecycle<T>;

/// A notifier that holds an async state in a plain field.
class _Host extends ChangeNotifier with NotifierResourcesMixin {
  AsyncState<int> value = const AsyncInitial();

  final List<AsyncState<int>> published = [];

  void write(AsyncState<int> next) {
    value = next;
    published.add(next);
  }
}

class _TaskWidget extends StatefulWidget {
  const _TaskWidget({required this.events});

  final Stream<int> events;

  @override
  State<_TaskWidget> createState() => _TaskWidgetState();
}

class _TaskWidgetState extends State<_TaskWidget>
    with StateResourcesMixin<_TaskWidget> {
  AsyncState<int> _count = const AsyncLoading();
  AsyncState<String> _label = const AsyncLoading();

  late final StreamTask<int> countTask;
  late final FutureTask<String> labelTask;
  late final _RecordingFutureTask<int> ownedTask;

  @override
  void initState() {
    super.initState();
    countTask = streamTask(
      build: () => widget.events,
      getState: () => _count,
      setState: (next) => setState(() => _count = next),
    )..startBuild();
    labelTask = futureTask(
      build: () async => 'count',
      getState: () => _label,
      setState: (next) => setState(() => _label = next),
    )..startBuild();
    ownedTask = _RecordingFutureTask<int>(
      build: () async => 1,
      getState: () => const AsyncInitial(),
      setState: (_) {},
    ).disposeWith(this);
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      '${_label.dataOrNull ?? '-'}: ${_count.dataOrNull ?? '-'}',
      textDirection: TextDirection.ltr,
    );
  }
}

void main() {
  group('NotifierResourcesMixin tasks', () {
    test('futureTask loads one part of a larger state', () async {
      final Completer<List<String>> load = Completer();
      final _ProductsNotifier notifier = _ProductsNotifier(() => load.future);
      addTearDown(notifier.dispose);

      notifier.search('app');
      load.complete(['apple']);
      await pumpEventQueue();

      expect(notifier.state.filters.query, 'app');
      expect(notifier.state.products.data, ['apple']);
    });

    test('a late task loads only when it is started', () async {
      final _LateNotifier notifier = _LateNotifier();
      addTearDown(notifier.dispose);

      expect(notifier.waiting.isDisposed, isFalse);
      expect(notifier.builds, 0);

      await pumpEventQueue();

      expect(notifier.builds, 1);
      expect(notifier.waitingBuilds, 0);
      expect(notifier.state, const AsyncData<int>(1));
    });

    test('futureTask forwards its options', () async {
      final _Host host = _Host();
      addTearDown(host.dispose);
      final List<Object> errors = [];
      final StateError failure = StateError('failed');

      final FutureTask<int> task = host.futureTask(
        build: () async => throw failure,
        getState: () => host.value,
        setState: host.write,
        onError: (error, _) => errors.add(error),
        loadingMessage: 'Loading',
      );
      await pumpEventQueue();

      expect(host.published, isEmpty);

      await expectLater(task.rebuild(), throwsA(failure));

      expect(host.published.first, const AsyncLoading<int>('Loading'));
      expect(host.value, isA<AsyncError<int>>());
      expect(errors, [failure]);
    });

    test('streamTask publishes each event', () async {
      final _Host host = _Host();
      addTearDown(host.dispose);
      final StreamController<int> events = StreamController();
      addTearDown(events.close);

      host
          .streamTask(
            build: () => events.stream,
            getState: () => host.value,
            setState: host.write,
          )
          .startBuild();

      events.add(1);
      await pumpEventQueue();
      events.add(2);
      await pumpEventQueue();

      expect(host.published.whereType<AsyncData<int>>(), const [
        AsyncData(1),
        AsyncData(2),
      ]);
    });

    test('disposes its tasks with the notifier', () async {
      final _Host host = _Host();
      final StreamController<int> events = StreamController();
      addTearDown(events.close);

      final FutureTask<int> future = host.futureTask(
        build: () async => 1,
        getState: () => host.value,
        setState: host.write,
      )..startBuild();
      final StreamTask<int> stream = host.streamTask(
        build: () => events.stream,
        getState: () => host.value,
        setState: host.write,
      )..startBuild();
      await pumpEventQueue();

      host.dispose();

      expect(future.isDisposed, isTrue);
      expect(stream.isDisposed, isTrue);
      expect(events.hasListener, isFalse);
    });

    test(
      'disposeWith returns the task and disposes it with the notifier',
      () async {
        final _Host host = _Host();
        final _RecordingFutureTask<int> task = _RecordingFutureTask<int>(
          build: () async => 1,
          getState: () => host.value,
          setState: host.write,
        )..startBuild();

        expect(task.disposeWith(host), same(task));

        await pumpEventQueue();

        expect(task.calls, ['initialize']);
        expect(host.value, const AsyncData<int>(1));

        host.dispose();

        expect(task.isDisposed, isTrue);
        expect(task.calls, ['initialize', 'dispose']);
      },
    );

    test('rejects tasks after disposal, and never builds them', () async {
      final _Host host = _Host();
      host.dispose();
      int builds = 0;

      expect(
        () => host.futureTask(
          build: () async => builds++,
          getState: () => host.value,
          setState: host.write,
        ),
        throwsStateError,
      );
      expect(
        () => host.streamTask<int>(
          build: () {
            builds++;
            return const Stream.empty();
          },
          getState: () => host.value,
          setState: host.write,
        ),
        throwsStateError,
      );
      final _RecordingFutureTask<int> owned = _RecordingFutureTask<int>(
        build: () async => builds++,
        getState: () => host.value,
        setState: host.write,
      )..startBuild();
      expect(() => owned.disposeWith(host), throwsStateError);
      expect(owned.isDisposed, isTrue);
      await pumpEventQueue();

      expect(builds, 0);
      expect(host.published, isEmpty);
    });
  });

  group('StateResourcesMixin tasks', () {
    testWidgets('tasks created in initState publish through setState', (
      tester,
    ) async {
      final StreamController<int> events = StreamController();
      addTearDown(events.close);

      await tester.pumpWidget(_TaskWidget(events: events.stream));
      await tester.pump();
      expect(find.text('count: -'), findsOneWidget);

      // The event arrives in a microtask, after the next frame.
      events.add(3);
      await tester.pump();
      await tester.pump();

      expect(find.text('count: 3'), findsOneWidget);
    });

    testWidgets('disposes its tasks with the state', (tester) async {
      final StreamController<int> events = StreamController();
      addTearDown(events.close);

      await tester.pumpWidget(_TaskWidget(events: events.stream));
      await tester.pump();

      final _TaskWidgetState state = tester.state(find.byType(_TaskWidget));

      await tester.pumpWidget(const SizedBox());

      expect(state.countTask.isDisposed, isTrue);
      expect(state.labelTask.isDisposed, isTrue);
      expect(state.ownedTask.calls, ['initialize', 'dispose']);
      expect(events.hasListener, isFalse);
    });

    testWidgets('rejects tasks after disposal', (tester) async {
      final StreamController<int> events = StreamController();
      addTearDown(events.close);

      await tester.pumpWidget(_TaskWidget(events: events.stream));

      final _TaskWidgetState state = tester.state(find.byType(_TaskWidget));

      await tester.pumpWidget(const SizedBox());

      expect(
        () => state.futureTask<int>(
          build: () async => 1,
          getState: () => const AsyncInitial(),
          setState: (_) {},
        ),
        throwsStateError,
      );
      expect(
        () => state.streamTask<int>(
          build: () => const Stream.empty(),
          getState: () => const AsyncInitial(),
          setState: (_) {},
        ),
        throwsStateError,
      );
      expect(
        () => _RecordingFutureTask<int>(
          build: () async => 1,
          getState: () => const AsyncInitial(),
          setState: (_) {},
        ).disposeWith(state),
        throwsStateError,
      );
    });
  });
}
