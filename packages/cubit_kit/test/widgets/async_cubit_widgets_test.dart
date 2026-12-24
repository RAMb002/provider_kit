import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pull_to_refresh.dart';
import '../helpers/swappable_provider.dart';
import '../helpers/test_cubits.dart';

typedef _ItemsCubit = TestFutureCubit<List<String>>;

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

/// Shows the items of the provided [_ItemsCubit].
class _ItemsView extends StatelessWidget {
  const _ItemsView();

  @override
  Widget build(BuildContext context) {
    return AsyncStateBuilder(
      source: (context) => context.source<_ItemsCubit>(),
      dataBuilder: (_, items, _) => Text(items.join(', ')),
    );
  }
}

void main() {
  testWidgets('shows loading, then the data', (tester) async {
    final Completer<List<String>> result = Completer();

    await tester.pumpWidget(
      _app(
        BlocProvider(
          create: (_) => _ItemsCubit(() => result.future),
          child: const _ItemsView(),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    result.complete(['a', 'b']);
    await tester.pump();
    expect(find.text('a, b'), findsOneWidget);
  });

  testWidgets('Retry of an error refreshes the Cubit', (tester) async {
    final _ItemsCubit cubit = _ItemsCubit(() async => throw 'Offline');
    addTearDown(cubit.close);
    await tester.pumpWidget(
      _app(BlocProvider.value(value: cubit, child: const _ItemsView())),
    );
    await tester.pump();
    expect(find.text('Offline'), findsOneWidget);

    cubit.load = () async => ['a'];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(cubit.builds, 2);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('Reload of empty data rebuilds the Cubit', (tester) async {
    final _ItemsCubit cubit = _ItemsCubit(() async => []);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      _app(BlocProvider.value(value: cubit, child: const _ItemsView())),
    );
    await tester.pump();
    expect(find.text('No data found'), findsOneWidget);
    final List<AsyncState<List<String>>> states = [];
    cubit.subscribe(states.add);

    cubit.load = () async => ['a'];
    await tester.tap(find.text('Reload'));
    await tester.pumpAndSettle();

    expect(states.first.isLoading, isTrue);
    expect(cubit.builds, 2);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('follows the Cubit a provider swaps in', (tester) async {
    final GlobalKey<SwappableProviderState<_ItemsCubit>> provider = GlobalKey();
    final _ItemsCubit first = _ItemsCubit(() async => ['first']);
    addTearDown(first.close);
    final _ItemsCubit second = _ItemsCubit(() async => throw 'Offline');
    addTearDown(second.close);
    await tester.pumpWidget(
      _app(
        SwappableProvider(
          key: provider,
          initialValue: first,
          child: const _ItemsView(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('first'), findsOneWidget);

    provider.currentState!.swap(second);
    await tester.pump();
    expect(find.text('Offline'), findsOneWidget);

    second.load = () async => ['second'];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('second'), findsOneWidget);
    expect(first.builds, 1);
  });

  testWidgets('pull to refresh keeps the data until the new arrives', (
    tester,
  ) async {
    int version = 1;
    final _ItemsCubit cubit = _ItemsCubit(() async => ['v${version++}']);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      refreshable(
        onRefresh: cubit.refresh,
        child: BlocProvider.value(value: cubit, child: const _ItemsView()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('v1'), findsOneWidget);

    await pullDown(tester);
    await tester.pumpAndSettle();

    expect(find.text('v2'), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('pull to refresh catches the failure, as documented', (
    tester,
  ) async {
    final _ItemsCubit cubit = _ItemsCubit(() async => ['kept']);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      refreshable(
        onRefresh: () async {
          try {
            await cubit.refresh();
          } catch (_) {
            // The Cubit keeps the data and reports the failure.
          }
        },
        child: BlocProvider.value(value: cubit, child: const _ItemsView()),
      ),
    );
    await tester.pumpAndSettle();
    cubit.load = () async => throw 'Offline';

    await pullDown(tester);
    await tester.pumpAndSettle();

    expect(find.text('kept'), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(cubit.errors, ['Offline']);
  });

  testWidgets('AsyncStateView reloads through the task of a Cubit', (
    tester,
  ) async {
    final _PartCubit cubit = _PartCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      _app(
        BlocProvider.value(
          value: cubit,
          child: StateBuilder(
            source: (context) => context.source<_PartCubit>(),
            builder: (context, state, _) => AsyncStateView(
              state: state.items,
              operations: context.source<_PartCubit>().itemsTask,
              dataBuilder: (_, items, _) => Text(items.join(', ')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No data found'), findsOneWidget);

    cubit.items = ['a'];
    await tester.tap(find.text('Reload'));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
  });
}

typedef _PartState = ({int filter, AsyncState<List<String>> items});

/// A Cubit whose task loads one part of its state.
class _PartCubit extends SourceCubit<_PartState> {
  _PartCubit() : super((filter: 0, items: const AsyncLoading())) {
    itemsTask.refresh();
  }

  List<String> items = [];

  late final FutureTask<List<String>> itemsTask = futureTask(
    build: () async => items,
    getState: () => state.items,
    setState: (items) => emit((filter: state.filter, items: items)),
  );
}
