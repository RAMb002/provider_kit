part of 'state_listener.dart';

/// Provider.of-style implementation.
///
/// Resolves a Provider-managed [core.StateListenable] directly.
class _StateListenerOf<P extends core.StateListenable<T>, T>
    extends _CallbackStateListenerBase<P, T> {
  const _StateListenerOf({
    super.key,
    required super.listener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });
}
