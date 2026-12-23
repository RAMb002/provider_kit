import 'dart:async';

import 'package:state_core/src/resources/disposable.dart';
import 'package:state_core/src/resources/resource_scope.dart';

/// Adds `disposeWith` to every [Disposable], such as a task or a mutation.
extension DisposableDisposeWith<TDisposable extends Disposable> on TDisposable {
  /// {@template state_core.dispose_with}
  /// Disposes this resource when [scope] is disposed, and returns it.
  ///
  /// Use it for resources you create yourself:
  ///
  /// ```dart
  /// late final StreamSubscription<User> subscription =
  ///     users.listen(showUser).disposeWith(this);
  /// ```
  ///
  /// When [scope] is already disposed, the resource is disposed at once and a
  /// [StateError] is thrown.
  /// {@endtemplate}
  TDisposable disposeWith(ResourceScope scope) {
    scope.ownResource(dispose);
    return this;
  }
}

/// Adds `disposeWith` to a [StreamSubscription], which cancels it.
extension StreamSubscriptionDisposeWith<
  TSubscription extends StreamSubscription<Object?>
>
    on TSubscription {
  /// {@macro state_core.dispose_with}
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
  /// {@macro state_core.dispose_with}
  Timer disposeWith(ResourceScope scope) {
    scope.ownResource(cancel);
    return this;
  }
}
