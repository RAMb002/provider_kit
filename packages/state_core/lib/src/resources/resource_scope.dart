import 'package:meta/meta.dart';

/// An owner that disposes resources together with itself.
///
/// Pass it to `disposeWith` to dispose a resource you created yourself when
/// the owner is disposed.
abstract interface class ResourceScope {
  /// Calls [dispose] when this scope is disposed.
  ///
  /// When the scope is already disposed, calls [dispose] at once and throws a
  /// [StateError].
  @internal
  void ownResource(void Function() dispose);
}
