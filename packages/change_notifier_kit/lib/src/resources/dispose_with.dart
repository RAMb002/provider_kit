import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:change_notifier_kit/src/resources/resource_scope.dart';
import 'package:flutter/foundation.dart';

// The extensions call ResourceScope.ownResource, which is internal to this
// package.
// ignore_for_file: invalid_use_of_internal_member

/// {@template change_notifier_kit.dispose_with}
/// Disposes this resource when [scope] is disposed, and returns it.
///
/// Use it for resources you create yourself, in a notifier with
/// `NotifierResourcesMixin` or a `State` with `StateResourcesMixin`:
///
/// ```dart
/// late final TextEditingController search =
///     TextEditingController().disposeWith(this);
/// ```
///
/// When [scope] is already disposed, the resource is disposed at once and a
/// [StateError] is thrown.
/// {@endtemplate}
extension AsyncTaskDisposeWith<TTask extends AsyncTask<Object?>> on TTask {
  /// {@macro change_notifier_kit.dispose_with}
  TTask disposeWith(ResourceScope scope) {
    scope.ownResource(dispose);
    return this;
  }
}

/// Adds `disposeWith` to every [ChangeNotifier], such as a
/// `TextEditingController`, a `ScrollController`, or a `FocusNode`.
extension ChangeNotifierDisposeWith<TNotifier extends ChangeNotifier>
    on TNotifier {
  /// {@macro change_notifier_kit.dispose_with}
  TNotifier disposeWith(ResourceScope scope) {
    scope.ownResource(dispose);
    return this;
  }
}

/// Adds `disposeWith` to a [StreamSubscription], which cancels it.
extension StreamSubscriptionDisposeWith<
  TSubscription extends StreamSubscription<Object?>
>
    on TSubscription {
  /// {@macro change_notifier_kit.dispose_with}
  ///
  /// The subscription is cancelled without waiting for the cancellation to
  /// complete.
  TSubscription disposeWith(ResourceScope scope) {
    scope.ownResource(() => unawaited(cancel()));
    return this;
  }
}

/// Adds `disposeWith` to a [Timer], which cancels it.
extension TimerDisposeWith on Timer {
  /// {@macro change_notifier_kit.dispose_with}
  Timer disposeWith(ResourceScope scope) {
    scope.ownResource(cancel);
    return this;
  }
}
