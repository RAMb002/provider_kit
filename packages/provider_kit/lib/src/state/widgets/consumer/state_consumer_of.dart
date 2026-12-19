part of 'state_consumer.dart';

/// Provider.of-style implementation.
///
/// Resolves a Provider-managed [core.StateListenable] directly.
class _StateConsumerOf<P extends core.StateListenable<T>, T>
    extends _CallbackStateConsumerBase<P, T> {
  const _StateConsumerOf({
    super.key,
    required super.builder,
    required super.listener,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });
}
