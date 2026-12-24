import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/uncaught_errors.dart';

/// A Cubit that keeps another base class.
class _PlainCubit extends Cubit<int> with BlocSourceMixin<int> {
  _PlainCubit() : super(0);

  void set(int value) => emit(value);
}

class _PlainBloc extends Bloc<int, int> with BlocSourceMixin<int> {
  _PlainBloc() : super(0) {
    on<int>((event, emit) => emit(event));
  }
}

void main() {
  group('BlocSourceMixin', () {
    late _PlainCubit cubit;

    setUp(() => cubit = _PlainCubit());
    tearDown(() => cubit.close());

    test('makes a Cubit a source with its current state', () {
      final StateSource<int> source = cubit;

      cubit.set(1);

      expect(source.state, 1);
    });

    test('delivers every new state, but not the current one', () async {
      cubit.set(1);
      final List<int> states = [];
      cubit.subscribe(states.add);
      await pumpEventQueue();

      cubit
        ..set(2)
        ..set(3);
      await pumpEventQueue();

      expect(states, [2, 3]);
    });

    test('creates an independent subscription on every call', () async {
      final List<int> states = [];
      final StateSubscription first = cubit.subscribe(states.add);
      cubit.subscribe(states.add);

      cubit.set(1);
      await pumpEventQueue();
      first.cancel();
      cubit.set(2);
      await pumpEventQueue();

      expect(states, [1, 1, 2]);
    });

    test('delivers nothing after cancel, even a state already set', () async {
      final List<int> states = [];
      final StateSubscription subscription = cubit.subscribe(states.add);

      cubit.set(1);
      subscription
        ..cancel()
        ..cancel();
      await pumpEventQueue();

      expect(states, isEmpty);
    });

    test('a listener can cancel another one during a notification', () async {
      final List<int> states = [];
      late final StateSubscription second;
      cubit.subscribe((_) => second.cancel());
      second = cubit.subscribe(states.add);

      cubit.set(1);
      await pumpEventQueue();

      expect(states, isEmpty);
    });

    test(
      'calls a listener added during a notification from the next change on',
      () async {
        final List<int> states = [];
        cubit.subscribe((state) {
          if (state == 1) cubit.subscribe(states.add);
        });

        cubit.set(1);
        await pumpEventQueue();
        expect(states, isEmpty);

        cubit.set(2);
        await pumpEventQueue();
        expect(states, [2]);
      },
    );

    test('a throwing listener does not stop the others', () async {
      final List<int> states = [];

      final List<Object> uncaught = await runCatchingUncaught(() async {
        cubit
          ..subscribe((_) => throw StateError('listener'))
          ..subscribe(states.add)
          ..set(1);
        await pumpEventQueue();
      });

      expect(uncaught.single, isStateError);
      expect(states, [1]);
    });

    test('delivers nothing once the Cubit is closed', () async {
      final List<int> states = [];
      cubit.subscribe(states.add);

      await cubit.close();
      cubit.subscribe(states.add).cancel();
      await pumpEventQueue();

      expect(states, isEmpty);
    });

    test('makes a Bloc a source', () async {
      final _PlainBloc bloc = _PlainBloc();
      addTearDown(bloc.close);
      final List<int> states = [];
      bloc.subscribe(states.add);

      bloc
        ..add(1)
        ..add(2);
      await pumpEventQueue();

      expect(bloc.state, 2);
      expect(states, [1, 2]);
    });
  });
}
