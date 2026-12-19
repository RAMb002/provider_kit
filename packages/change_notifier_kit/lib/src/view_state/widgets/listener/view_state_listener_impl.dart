part of 'view_state_listener.dart';

/// Private implementation of [ViewStateListener].
///
/// Configures a listener for a directly provided [ViewStateListenable].
class _ViewStateListener<T> extends ViewStateListenerBase<T> {
  const _ViewStateListener({
    super.key,
    required super.listenable,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });
}
