import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/hidden_names.dart';

void main() {
  test('the public library exports only what an app uses', () {
    // This file stops compiling when cubit_kit.dart exports one of these
    // names too, because each name would have two meanings.
    expect([
      configureAsyncState,
      configureMutations,
      resetAsyncStateForTesting,
      resetMutationsForTesting,
      AsyncTaskHost,
      BlocResourcesMixin,
      Disposable,
      EventTaskLink,
      EventTasks,
      HandlerRun,
      ResourceOwner,
      StatePart,
      abandonAsyncTaskBuild,
      attachAsyncTaskHost,
      lookUpSource,
      reportTaskErrors,
      Bloc,
      BlocProvider,
      Cubit,
    ], everyElement(isNotNull));

    // One name of each package that it re-exports.
    expect([
      SourceCubit<int>,
      FutureTask<int>,
      Mutation<int>,
      Debounce,
      StateBuilder<int>,
      ResourceScope,
    ], everyElement(isNotNull));
  });
}
