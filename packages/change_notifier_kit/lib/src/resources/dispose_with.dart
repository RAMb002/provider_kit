import 'package:flutter/foundation.dart';
import 'package:state_core/state_core.dart' show ResourceScope;

/// Adds `disposeWith` to every [ChangeNotifier], such as a
/// `TextEditingController`, a `ScrollController`, or a `FocusNode`.
extension ChangeNotifierDisposeWith<TNotifier extends ChangeNotifier>
    on TNotifier {
  /// Disposes this notifier when [scope] is disposed, and returns it.
  ///
  /// Use it for notifiers you create yourself, in a `StateNotifier`, a notifier
  /// with `NotifierResourcesMixin`, or a `State` with `StateResourcesMixin`:
  ///
  /// ```dart
  /// late final TextEditingController search =
  ///     TextEditingController().disposeWith(this);
  /// ```
  ///
  /// When [scope] is already disposed, the notifier is disposed at once and a
  /// [StateError] is thrown.
  TNotifier disposeWith(ResourceScope scope) {
    // Only this project's packages may call it.
    // ignore: invalid_use_of_internal_member
    scope.ownResource(dispose);
    return this;
  }
}
