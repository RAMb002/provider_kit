import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pull_to_refresh.dart';
import '../helpers/swappable_provider.dart';

sealed class _TodosEvent {
  const _TodosEvent();
}

final class _TodosRequested extends _TodosEvent {
  const _TodosRequested();
}

final class _TodoAdded extends _TodosEvent {
  const _TodoAdded(this.todo);

  final String todo;
}

/// Loads its whole state.
class _TodosBloc extends SourceBloc<_TodosEvent, AsyncState<List<String>>> {
  _TodosBloc(this.load) : super(const AsyncInitial()) {
    on<_TodosRequested>((event, emit) => todosTask.refresh());
    on<_TodoAdded>((event, emit) async {
      await addMutation.run(() => write(event.todo));
    });
  }

  Future<List<String>> Function() load;
  Future<void> Function(String todo) write = (_) async {};

  final List<_TodosEvent> events = [];

  late final FutureTask<List<String>> todosTask = futureTask(
    build: () => load(),
    loadEvent: const _TodosRequested(),
  );
  late final Mutation<void> addMutation = mutation();

  @override
  void onEvent(_TodosEvent event) {
    super.onEvent(event);
    events.add(event);
  }
}

typedef _ChatState = ({bool isMuted, AsyncState<List<String>> messages});

/// Loads one part of its state through a stream.
class _ChatBloc extends SourceBloc<_TodosEvent, _ChatState> {
  _ChatBloc(this.open)
    : super((isMuted: false, messages: const AsyncInitial())) {
    on<_TodosRequested>((event, emit) => messagesTask.refresh());
  }

  final Stream<List<String>> Function() open;

  late final StreamTask<List<String>> messagesTask = streamTask(
    build: open,
    loadEvent: const _TodosRequested(),
    select: (state) => state.messages,
    update: (state, messages) => (isMuted: state.isMuted, messages: messages),
  );
}

/// Shows the todos of the provided [_TodosBloc], as the README does.
class _TodosView extends StatelessWidget {
  const _TodosView();

  @override
  Widget build(BuildContext context) {
    return StateBuilder(
      source: (context) => context.source<_TodosBloc>(),
      builder: (context, state, _) => AsyncStateView(
        state: state,
        operations: context.source<_TodosBloc>().todosTask,
        dataBuilder: (_, todos, _) => Text(todos.join(', ')),
      ),
    );
  }
}

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  /// A Bloc that has requested its todos.
  _TodosBloc createBloc(Future<List<String>> Function() load) {
    final _TodosBloc bloc = _TodosBloc(load)..add(const _TodosRequested());
    addTearDown(bloc.close);

    return bloc;
  }

  testWidgets('shows loading, then the data', (tester) async {
    final Completer<List<String>> result = Completer();
    await tester.pumpWidget(
      _app(
        BlocProvider(
          create: (_) =>
              _TodosBloc(() => result.future)..add(const _TodosRequested()),
          child: const _TodosView(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    result.complete(['milk', 'bread']);
    await tester.pumpAndSettle();
    expect(find.text('milk, bread'), findsOneWidget);
  });

  testWidgets('AsyncStateBuilder shows a Bloc that is loaded as a whole', (
    tester,
  ) async {
    final _TodosBloc bloc = createBloc(() async => throw 'Offline');
    await tester.pumpWidget(
      _app(
        BlocProvider.value(
          value: bloc,
          child: AsyncStateBuilder(
            source: (context) => context.source<_TodosBloc>(),
            dataBuilder: (_, todos, _) => Text(todos.join(', ')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Offline'), findsOneWidget);

    bloc.load = () async => ['milk'];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('milk'), findsOneWidget);
  });

  testWidgets('Retry of an error adds the load event', (tester) async {
    final _TodosBloc bloc = createBloc(() async => throw 'Offline');
    await tester.pumpWidget(
      _app(BlocProvider.value(value: bloc, child: const _TodosView())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Offline'), findsOneWidget);
    bloc.events.clear();

    bloc.load = () async => ['milk'];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(bloc.events, [const _TodosRequested()]);
    expect(find.text('milk'), findsOneWidget);
  });

  testWidgets('Reload of empty data adds the load event', (tester) async {
    final _TodosBloc bloc = createBloc(() async => []);
    await tester.pumpWidget(
      _app(BlocProvider.value(value: bloc, child: const _TodosView())),
    );
    await tester.pumpAndSettle();
    expect(find.text('No data found'), findsOneWidget);
    bloc.events.clear();
    final List<AsyncState<List<String>>> states = [];
    bloc.subscribe(states.add);

    bloc.load = () async => ['milk'];
    await tester.tap(find.text('Reload'));
    await tester.pumpAndSettle();

    expect(bloc.events, [const _TodosRequested()]);
    expect(states.first.isLoading, isTrue);
    expect(find.text('milk'), findsOneWidget);
  });

  testWidgets('follows the Bloc a provider swaps in, and reloads that one', (
    tester,
  ) async {
    final GlobalKey<SwappableProviderState<_TodosBloc>> provider = GlobalKey();
    final _TodosBloc first = createBloc(() async => const []);
    final _TodosBloc second = createBloc(() async => const []);
    await tester.pumpWidget(
      _app(
        SwappableProvider(
          key: provider,
          initialValue: first,
          child: const _TodosView(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    first.events.clear();
    second.events.clear();

    // Both Blocs have the same state, so only the provider tells them apart.
    expect(first.state, second.state);
    provider.currentState!.swap(second);
    await tester.pump();
    second.load = () async => ['of the second'];
    await tester.tap(find.text('Reload'));
    await tester.pumpAndSettle();

    expect(first.events, isEmpty);
    expect(second.events, [const _TodosRequested()]);
    expect(find.text('of the second'), findsOneWidget);
  });

  testWidgets('pull to refresh keeps the data until the new arrives', (
    tester,
  ) async {
    int version = 1;
    final _TodosBloc bloc = createBloc(() async => ['v${version++}']);
    await tester.pumpWidget(
      refreshable(
        onRefresh: bloc.todosTask.refresh,
        child: BlocProvider.value(value: bloc, child: const _TodosView()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('v1'), findsOneWidget);

    final Completer<List<String>> result = Completer();
    bloc.load = () => result.future;
    await pullDown(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    expect(find.text('v1'), findsOneWidget);

    result.complete(['v2']);
    await tester.pumpAndSettle();
    expect(find.text('v2'), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('pull to refresh ends without an error when the load fails', (
    tester,
  ) async {
    final _TodosBloc bloc = createBloc(() async => ['kept']);
    await tester.pumpWidget(
      refreshable(
        onRefresh: bloc.todosTask.refresh,
        child: BlocProvider.value(value: bloc, child: const _TodosView()),
      ),
    );
    await tester.pumpAndSettle();
    bloc.load = () async => throw 'Offline';

    await pullDown(tester);
    await tester.pumpAndSettle();

    expect(find.text('kept'), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pull to refresh ends when the new stream has data', (
    tester,
  ) async {
    int opened = 0;
    final _ChatBloc bloc = _ChatBloc(() {
      final StreamController<List<String>> messages = StreamController();
      addTearDown(() => unawaited(messages.close()));
      messages.add(['stream ${++opened}']);
      return messages.stream;
    })..add(const _TodosRequested());
    await tester.pumpWidget(
      refreshable(
        onRefresh: bloc.messagesTask.refresh,
        child: BlocProvider.value(
          value: bloc,
          child: StateBuilder(
            source: (context) => context.source<_ChatBloc>(),
            builder: (context, state, _) => AsyncStateView(
              state: state.messages,
              operations: context.source<_ChatBloc>().messagesTask,
              dataBuilder: (_, messages, _) => Text(messages.join(', ')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('stream 1'), findsOneWidget);

    await pullDown(tester);
    // Dart completes the cancel of a stream outside the fake clock.
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }
    await tester.pumpAndSettle();

    expect(find.text('stream 2'), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    await tester.runAsync(bloc.close);
  });

  testWidgets('a widget shows a mutation that an event runs', (tester) async {
    final _TodosBloc bloc = createBloc(() async => []);
    final Completer<void> written = Completer();
    bloc.write = (_) => written.future;
    await tester.pumpWidget(
      _app(
        BlocProvider.value(
          value: bloc,
          child: StateBuilder(
            source: (context) => context.source<_TodosBloc>().addMutation,
            builder: (_, state, _) => Text(state.isLoading ? 'busy' : 'ready'),
          ),
        ),
      ),
    );
    expect(find.text('ready'), findsOneWidget);

    bloc.add(const _TodoAdded('milk'));
    await tester.pumpAndSettle();
    expect(find.text('busy'), findsOneWidget);

    written.complete();
    await tester.pumpAndSettle();
    expect(find.text('ready'), findsOneWidget);
  });

  testWidgets('the widgets of flutter_bloc work beside them', (tester) async {
    final _TodosBloc bloc = _TodosBloc(() async => ['milk']);
    addTearDown(bloc.close);
    final List<int> heard = [];
    await tester.pumpWidget(
      _app(
        BlocProvider.value(
          value: bloc,
          child: BlocConsumer<_TodosBloc, AsyncState<List<String>>>(
            listenWhen: (_, state) => state.isData,
            listener: (_, state) => heard.add(state.data.length),
            builder: (_, state) => Column(
              children: [
                Text('bloc ${state.dataOrNull}'),
                BlocSelector<_TodosBloc, AsyncState<List<String>>, bool>(
                  selector: (state) => state.isData,
                  builder: (_, isData) => Text('data $isData'),
                ),
                const _TodosView(),
              ],
            ),
          ),
        ),
      ),
    );

    bloc.add(const _TodosRequested());
    await tester.pumpAndSettle();

    expect(find.text('bloc [milk]'), findsOneWidget);
    expect(find.text('data true'), findsOneWidget);
    expect(find.text('milk'), findsOneWidget);
    expect(heard, [1]);
  });
}
