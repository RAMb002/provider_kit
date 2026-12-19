part of 'view_state_consumer.dart';

/// Private implementation of [ViewStateConsumer].
///
/// Configures a consumer for a directly provided [core.ViewStateListenable].
class _ViewStateConsumer<T>
    extends ProviderViewStateConsumerBase<core.ViewStateListenable<T>, T> {
  const _ViewStateConsumer({
    super.key,
    required core.ViewStateListenable<T> listenable,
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
  }) : super(listenable: listenable);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      DiagnosticsProperty<core.ViewStateListenable<T>>(
        'listenable',
        listenable!,
      ),
    );
  }
}
