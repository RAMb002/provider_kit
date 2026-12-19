part of 'view_state_listener.dart';

/// Private implementation of [ViewStateListener.of].
///
/// Resolves the [core.ViewStateListenable] from the widget tree through
/// [ProviderResolver].
class _ViewStateListenerOf<P extends core.ViewStateListenable<T>, T>
    extends ProviderViewStateListenerBase<P, T> {
  const _ViewStateListenerOf({
    super.key,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super(listenable: null);
}
