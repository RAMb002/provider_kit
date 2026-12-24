import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/swappable_provider.dart';
import '../helpers/test_cubits.dart';

/// Holds a mutation that widgets show.
class _AuthCubit extends SourceCubit<bool> {
  _AuthCubit() : super(false);

  late final Mutation<void> signInMutation = mutation();

  Future<void> signIn(Future<void> Function() request) async {
    final MutationResult<void> result = await signInMutation.run(request);
    if (result is MutationSucceeded<void>) emit(true);
  }
}

/// Builds the widget under test, looking the counter up through
/// `context.source`. It reports the states it builds to [built], and those it
/// hears to [heard].
typedef _WidgetFactory = Widget Function(List<int> built, List<int> heard);

final List<({String name, _WidgetFactory build})> _widgets = [
  (
    name: 'StateBuilder',
    build: (built, heard) => StateBuilder(
      source: (context) => context.source<CounterCubit>(),
      builder: (_, count, _) {
        built.add(count);
        return const SizedBox();
      },
    ),
  ),
  (
    name: 'StateListener',
    build: (built, heard) => StateListener(
      source: (context) => context.source<CounterCubit>(),
      listener: (_, count) => heard.add(count),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'StateConsumer',
    build: (built, heard) => StateConsumer(
      source: (context) => context.source<CounterCubit>(),
      builder: (_, count, _) {
        built.add(count);
        return const SizedBox();
      },
      listener: (_, count) => heard.add(count),
    ),
  ),
  (
    name: 'StateBuilder.combine',
    build: (built, heard) => StateBuilder.combine(
      source: (context) => context.source<CounterCubit>().watch,
      builder: (_, count, _) {
        built.add(count);
        return const SizedBox();
      },
    ),
  ),
  (
    name: 'StateListener.combine',
    build: (built, heard) => StateListener.combine(
      source: (context) => context.source<CounterCubit>().watch,
      listener: (_, count) => heard.add(count),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'StateConsumer.combine',
    build: (built, heard) => StateConsumer.combine(
      source: (context) => context.source<CounterCubit>().watch,
      builder: (_, count, _) {
        built.add(count);
        return const SizedBox();
      },
      listener: (_, count) => heard.add(count),
    ),
  ),
  (
    name: 'WatchBuilder',
    build: (built, heard) => WatchBuilder(
      builder: (context, _) {
        built.add(context.source<CounterCubit>().watch);
        return const SizedBox();
      },
    ),
  ),
];

void main() {
  for (final (:String name, :_WidgetFactory build) in _widgets) {
    final bool builds = !name.startsWith('StateListener');
    final bool hears = name.contains('Listener') || name.contains('Consumer');

    testWidgets('$name follows a Cubit, and the one a provider swaps in', (
      tester,
    ) async {
      final GlobalKey<SwappableProviderState<CounterCubit>> provider =
          GlobalKey();
      final CounterCubit first = CounterCubit();
      addTearDown(first.close);
      final CounterCubit second = CounterCubit(10);
      addTearDown(second.close);
      final List<int> built = [];
      final List<int> heard = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<CounterCubit>(
            key: provider,
            initialValue: first,
            child: build(built, heard),
          ),
        ),
      );
      first.increment();
      await tester.pumpAndSettle();

      provider.currentState!.swap(second);
      await tester.pump();

      expect(built, builds ? [0, 1, 10] : isEmpty);
      expect(heard, hears ? [1] : isEmpty);
      expect(first.subscriberCount, 0);
      expect(second.subscriberCount, 1);

      first.increment();
      second.increment();
      await tester.pumpAndSettle();

      expect(built, builds ? [0, 1, 10, 11] : isEmpty);
      expect(heard, hears ? [1, 11] : isEmpty);

      await tester.pumpWidget(const SizedBox());
      expect(second.subscriberCount, 0);
    });
  }

  testWidgets('a widget shows a mutation of a provided Cubit', (tester) async {
    late _AuthCubit cubit;
    await tester.pumpWidget(
      host(
        BlocProvider<_AuthCubit>(
          create: (_) => cubit = _AuthCubit(),
          child: StateBuilder(
            source: (context) => context.source<_AuthCubit>().signInMutation,
            builder: (_, state, _) => Text(state.isLoading ? 'busy' : 'ready'),
          ),
        ),
      ),
    );
    expect(find.text('ready'), findsOneWidget);

    final Future<void> signIn = cubit.signIn(
      () => Future.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();
    expect(find.text('busy'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await signIn;
    await tester.pump();
    expect(find.text('ready'), findsOneWidget);
    expect(cubit.state, isTrue);
  });

  testWidgets('the widgets of flutter_bloc work beside them', (tester) async {
    final CounterCubit counter = CounterCubit();
    addTearDown(counter.close);
    final List<int> heard = [];

    await tester.pumpWidget(
      host(
        MultiBlocProvider(
          providers: [BlocProvider<CounterCubit>.value(value: counter)],
          child: BlocListener<CounterCubit, int>(
            listener: (_, count) => heard.add(count),
            child: Column(
              children: [
                BlocBuilder<CounterCubit, int>(
                  builder: (_, count) => Text('bloc $count'),
                ),
                BlocSelector<CounterCubit, int, bool>(
                  selector: (count) => count.isEven,
                  builder: (_, isEven) => Text('even $isEven'),
                ),
                Builder(
                  builder: (context) {
                    return Text('watch ${context.watch<CounterCubit>().state}');
                  },
                ),
                StateBuilder(
                  source: (context) => context.source<CounterCubit>(),
                  builder: (_, count, _) => Text('kit $count'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    counter.increment();
    await tester.pumpAndSettle();

    expect(find.text('bloc 1'), findsOneWidget);
    expect(find.text('even false'), findsOneWidget);
    expect(find.text('watch 1'), findsOneWidget);
    expect(find.text('kit 1'), findsOneWidget);
    expect(heard, [1]);
  });
}
