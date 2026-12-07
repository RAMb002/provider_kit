import 'package:change_notifier_kit/src/core/change_notifier_kit_core.dart';
import 'package:change_notifier_kit/src/observer/change.dart';
import 'package:change_notifier_kit/src/observer/notifier_observer.dart';
import 'package:flutter/foundation.dart';

class DebugNotifierObserver extends NotifierObserver {
  @override
  void onCreate(NotifierBase notifier) {
    super.onCreate(notifier);

    debugPrint('[ChangeNotifierKit] Created: ${notifier.runtimeType}');
  }

  @override
  void onChange(NotifierBase notifier, Change change) {
    super.onChange(notifier, change);

    debugPrint(
      '[ChangeNotifierKit] ${notifier.runtimeType}: '
      '${change.currentState.runtimeType} '
      '→ ${change.nextState.runtimeType}',
    );

    debugPrint('  Previous: ${change.currentState}');

    debugPrint('  Current:  ${change.nextState}');
  }

  @override
  void onError(NotifierBase notifier, Object error, StackTrace stackTrace) {
    super.onError(notifier, error, stackTrace);

    debugPrint('[ChangeNotifierKit] Error in ${notifier.runtimeType}: $error');

    debugPrint(stackTrace.toString());
  }

  @override
  void onDispose(NotifierBase notifier) {
    super.onDispose(notifier);

    debugPrint('[ChangeNotifierKit] Disposed: ${notifier.runtimeType}');
  }
}
