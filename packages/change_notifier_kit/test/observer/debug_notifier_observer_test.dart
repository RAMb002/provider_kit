import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_notifiers.dart';

void main() {
  final DebugNotifierObserver observer = DebugNotifierObserver();
  late TestStateNotifier<int> notifier;
  late List<String> logs;

  setUp(() {
    notifier = TestStateNotifier<int>(0);
    logs = <String>[];

    final DebugPrintCallback originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message!);
    addTearDown(() {
      debugPrint = originalDebugPrint;
      notifier.dispose();
    });
  });

  test('prints a creation', () {
    observer.onCreate(notifier);

    expect(logs, <String>[
      '[ChangeNotifierKit] Created: TestStateNotifier<int>',
    ]);
  });

  test('prints a change with both states', () {
    observer.onChange(notifier, const StateChange<int>(previous: 0, next: 1));

    expect(logs, <String>[
      '[ChangeNotifierKit] TestStateNotifier<int>: int → int',
      '  Previous: 0',
      '  Current:  1',
    ]);
  });

  test('prints an error and its stack trace', () {
    final StateError error = StateError('failed');
    final StackTrace stackTrace = StackTrace.current;

    observer.onError(notifier, error, stackTrace);

    expect(logs, <String>[
      '[ChangeNotifierKit] Error in TestStateNotifier<int>: $error',
      stackTrace.toString(),
    ]);
  });

  test('prints a disposal', () {
    observer.onDispose(notifier);

    expect(logs, <String>[
      '[ChangeNotifierKit] Disposed: TestStateNotifier<int>',
    ]);
  });
}
