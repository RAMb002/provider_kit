import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import 'support/hidden_names.dart';

void main() {
  test('the public library hides how packages step into a task', () {
    // This file stops compiling when async_state.dart exports one of these
    // names too, because each name would have two meanings.
    expect(AsyncTaskHost, isNotNull);
    expect(abandonAsyncTaskBuild, isNotNull);
    expect(attachAsyncTaskHost, isNotNull);
    expect(Disposable, isNotNull);

    expect(FutureTask<int>, isNotNull);
  });
}
