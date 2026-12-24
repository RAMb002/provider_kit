import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/swappable_provider.dart';
import '../helpers/test_cubits.dart';

/// A provided object that isn't a Cubit.
class _Repository {
  _Repository(this.name);

  final String name;
}

/// Records what `context.source` returns in each of its builds.
class _Lookup<T extends Object> extends StatelessWidget {
  const _Lookup(this.found);

  final List<T> found;

  @override
  Widget build(BuildContext context) {
    found.add(context.source<T>());
    return const SizedBox();
  }
}

void main() {
  group('context.source', () {
    testWidgets('returns the nearest provided Cubit', (tester) async {
      final CounterCubit outer = CounterCubit(1);
      addTearDown(outer.close);
      final CounterCubit inner = CounterCubit(2);
      addTearDown(inner.close);
      final List<CounterCubit> found = [];

      await tester.pumpWidget(
        BlocProvider<CounterCubit>.value(
          value: outer,
          child: BlocProvider<CounterCubit>.value(
            value: inner,
            child: _Lookup<CounterCubit>(found),
          ),
        ),
      );

      expect(found, [same(inner)]);
    });

    testWidgets(
      'rebuilds when the provider replaces the Cubit, not when it emits',
      (tester) async {
        final GlobalKey<SwappableProviderState<CounterCubit>> provider =
            GlobalKey();
        final CounterCubit first = CounterCubit();
        addTearDown(first.close);
        final CounterCubit second = CounterCubit();
        addTearDown(second.close);
        final List<CounterCubit> found = [];

        await tester.pumpWidget(
          SwappableProvider<CounterCubit>(
            key: provider,
            initialValue: first,
            child: _Lookup<CounterCubit>(found),
          ),
        );
        first.increment();
        await tester.pumpAndSettle();
        expect(found, [same(first)]);

        provider.currentState!.swap(second);
        await tester.pump();
        expect(found, [same(first), same(second)]);

        first.increment();
        second.increment();
        await tester.pumpAndSettle();
        expect(found, [same(first), same(second)]);
      },
    );

    testWidgets('creates a lazy Cubit, which its provider closes', (
      tester,
    ) async {
      late final CounterCubit created;
      final List<CounterCubit> found = [];

      await tester.pumpWidget(
        BlocProvider<CounterCubit>(
          create: (_) => created = CounterCubit(),
          child: _Lookup<CounterCubit>(found),
        ),
      );
      expect(found, [same(created)]);
      expect(created.isClosed, isFalse);

      await tester.pumpWidget(const SizedBox());
      expect(created.isClosed, isTrue);
    });

    testWidgets('looks up an object that is not a Cubit', (tester) async {
      final _Repository repository = _Repository('products');
      final List<_Repository> found = [];

      await tester.pumpWidget(
        RepositoryProvider<_Repository>.value(
          value: repository,
          child: _Lookup<_Repository>(found),
        ),
      );

      expect(found.single.name, 'products');
    });

    testWidgets('works in the builder of a LayoutBuilder', (tester) async {
      final CounterCubit counter = CounterCubit();
      addTearDown(counter.close);
      final List<CounterCubit> found = [];

      await tester.pumpWidget(
        BlocProvider<CounterCubit>.value(
          value: counter,
          child: LayoutBuilder(
            builder: (context, constraints) {
              found.add(context.source<CounterCubit>());
              return const SizedBox();
            },
          ),
        ),
      );

      expect(found, [same(counter)]);
    });

    testWidgets('throws ProviderNotFoundException when nothing provides it', (
      tester,
    ) async {
      await tester.pumpWidget(const _Lookup<CounterCubit>([]));

      expect(tester.takeException(), isA<ProviderNotFoundException>());
    });

    testWidgets('asserts outside a build, pointing to context.read', (
      tester,
    ) async {
      final CounterCubit counter = CounterCubit();
      addTearDown(counter.close);
      late BuildContext captured;

      await tester.pumpWidget(
        BlocProvider<CounterCubit>.value(
          value: counter,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(
        () => captured.source<CounterCubit>(),
        throwsA(
          isA<AssertionError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('context.source<CounterCubit>() was called outside'),
              contains('context.read<CounterCubit>()'),
            ),
          ),
        ),
      );
      expect(captured.read<CounterCubit>(), same(counter));
    });
  });
}
