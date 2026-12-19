part of 'view_state_consumer.dart';

/// Private implementation of [ViewStateConsumer.of].
///
/// Resolves a [core.ViewStateListenable] from the widget tree through
/// [ProviderResolver].
class _ViewStateConsumerOf<
  P extends core.ViewStateListenable<T>,
  T
> extends ProviderViewStateConsumerBase<P, T> {
  const _ViewStateConsumerOf({
    super.key,
    required super.dataBuilder,
    super.initialBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.errorBuilder,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.isSliver,
    super.child,
  }) : super(listenable: null);
}