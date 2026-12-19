part of 'view_state_listener.dart';

/// Private implementation of [ViewStateListener].
///
/// Configures a listener for a directly provided [core.ViewStateListenable].
class _ViewStateListener<T>
    extends ProviderViewStateListenerBase<core.ViewStateListenable<T>, T> {
  const _ViewStateListener({
    super.key,
    required core.ViewStateListenable<T> listenable,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super(listenable: listenable);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      DiagnosticsProperty<core.ViewStateListenable<T>>('listenable', listenable!),
    );
  }
}
