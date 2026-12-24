import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/items_bloc.dart';
import '../helpers/test_cubits.dart';

typedef _TodosCubit = TestFutureCubit<List<String>>;
typedef _TodosState = AsyncState<List<String>>;

class _MockTodosCubit extends MockCubit<_TodosState>
    with BlocSourceMixin<_TodosState>
    implements _TodosCubit {}

class _MockItemsBloc extends MockBloc<ItemsEvent, ItemsState>
    with BlocSourceMixin<ItemsState>
    implements ItemsBloc {}

class _MockItemsTask extends Mock implements FutureTask<String> {}

/// Matches a state whose items are shown as [text].
Matcher _hasItems(String text) {
  return isA<ItemsState>().having((state) => show(state.items), 'items', text);
}

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('blocTest with a FutureCubit', () {
    blocTest<_TodosCubit, _TodosState>(
      'sees the data of the initial build',
      build: () => _TodosCubit(() async => const ['milk']),
      expect: () => [
        const AsyncData<List<String>>(['milk']),
      ],
    );

    blocTest<_TodosCubit, _TodosState>(
      'sees a failed build as a state and as an error',
      build: () => _TodosCubit(() async => throw 'offline'),
      expect: () => [isA<AsyncError<List<String>>>()],
      errors: () => ['offline'],
    );

    blocTest<_TodosCubit, _TodosState>(
      'sees rebuild show loading, then the data',
      build: () =>
          _TodosCubit(() async => const ['milk'], startInitialBuild: false),
      act: (cubit) => cubit.rebuild(),
      expect: () => [
        const AsyncLoading<List<String>>(),
        const AsyncData<List<String>>(['milk']),
      ],
    );

    blocTest<_TodosCubit, _TodosState>(
      'keeps the data of seed while the initial build loads',
      build: () => _TodosCubit(() async => const ['milk']),
      seed: () => const AsyncData(['seed']),
      expect: () => [
        const AsyncData<List<String>>(['milk']),
      ],
    );
  });

  group('blocTest with a SourceBloc', () {
    blocTest<ItemsBloc, ItemsState>(
      'sees the states of a task',
      build: () => ItemsBloc()..load = () async => 'milk',
      act: (bloc) => bloc.add(const ItemsRequested()),
      expect: () => [_hasItems('loading'), _hasItems('data milk')],
    );

    blocTest<ItemsBloc, ItemsState>(
      'sees a load that is requested outside a handler',
      build: () => ItemsBloc()..load = () async => 'milk',
      act: (bloc) => bloc.itemsTask.refresh(),
      expect: () => [_hasItems('loading'), _hasItems('data milk')],
      verify: (bloc) => expect(bloc.added, [const ItemsRequested()]),
    );

    blocTest<ItemsBloc, ItemsState>(
      'keeps the data of seed while a refresh loads',
      build: () => ItemsBloc()..load = () async => 'milk',
      seed: () => const ItemsState(filter: 'b', items: AsyncData('seed')),
      act: (bloc) => bloc.add(const ItemsRequested()),
      expect: () => [_hasItems('data milk')],
      verify: (bloc) => expect(bloc.state.filter, 'b'),
    );

    blocTest<ItemsBloc, ItemsState>(
      'sees a failed load as a state and as one error',
      build: () => ItemsBloc()..load = () async => throw 'offline',
      act: (bloc) => bloc.add(const ItemsRequested()),
      expect: () => [_hasItems('loading'), _hasItems('error offline')],
      errors: () => ['offline'],
    );
  });

  group('A state widget', () {
    testWidgets('shows the states of a mocked Cubit', (tester) async {
      final _MockTodosCubit cubit = _MockTodosCubit();
      final StreamController<_TodosState> states = StreamController();
      addTearDown(() => unawaited(states.close()));
      whenListen(
        cubit,
        states.stream,
        initialState: const AsyncLoading<List<String>>(),
      );
      await tester.pumpWidget(
        _app(
          BlocProvider<_TodosCubit>.value(
            value: cubit,
            child: AsyncStateBuilder(
              source: (context) => context.source<_TodosCubit>(),
              dataBuilder: (_, todos, _) => Text(todos.join(', ')),
            ),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      states.add(const AsyncData(['milk']));
      await tester.pumpAndSettle();
      expect(find.text('milk'), findsOneWidget);
    });

    testWidgets('shows a mocked Bloc, and reloads a mocked task', (
      tester,
    ) async {
      final _MockItemsTask task = _MockItemsTask();
      when(task.rebuild).thenAnswer((_) async {});
      final _MockItemsBloc bloc = _MockItemsBloc();
      when(() => bloc.itemsTask).thenReturn(task);
      whenListen(
        bloc,
        const Stream<ItemsState>.empty(),
        initialState: const ItemsState(items: AsyncData('')),
      );
      await tester.pumpWidget(
        _app(
          BlocProvider<ItemsBloc>.value(
            value: bloc,
            child: StateBuilder(
              source: (context) => context.source<ItemsBloc>(),
              builder: (context, state, _) => AsyncStateView(
                state: state.items,
                operations: context.source<ItemsBloc>().itemsTask,
                emptyWhen: (items) => items.isEmpty,
                dataBuilder: (_, items, _) => Text(items),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Reload'));

      verify(task.rebuild).called(1);
    });
  });
}
