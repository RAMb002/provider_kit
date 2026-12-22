/// @docImport 'notifier_resources_mixin.dart';
/// @docImport 'state_resources_mixin.dart';
library;

import 'package:flutter/foundation.dart';

/// An owner that disposes resources together with itself.
///
/// [NotifierResourcesMixin] and [StateResourcesMixin] are resource scopes:
/// pass them to `disposeWith` to dispose a resource you created yourself
/// when they're disposed.
abstract interface class ResourceScope {
  /// Calls [dispose] when this scope is disposed.
  ///
  /// When the scope is already disposed, calls [dispose] at once and throws a
  /// [StateError].
  @internal
  void ownResource(VoidCallback dispose);
}
