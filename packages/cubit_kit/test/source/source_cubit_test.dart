import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/recording_observer.dart';
import '../helpers/test_cubits.dart';

void main() {
  test('works like any Cubit, and is a source', () async {
    final RecordingObserver observer = recordObserver();
    final CounterCubit cubit = CounterCubit(1);
    final List<int> streamed = [];
    final List<int> subscribed = [];
    cubit.stream.listen(streamed.add);
    cubit.subscribe(subscribed.add);

    cubit
      ..increment()
      ..increment();
    await pumpEventQueue();
    await cubit.close();

    expect(cubit, isA<Cubit<int>>());
    expect(cubit, isA<StateSource<int>>());
    expect(streamed, [2, 3]);
    expect(subscribed, [2, 3]);
    expect(observer.log, ['create', 'change 2', 'change 3', 'close']);
  });

  test('emit after close throws, like in every Cubit', () async {
    final CounterCubit cubit = CounterCubit();
    await cubit.close();

    expect(cubit.increment, throwsStateError);
  });
}
