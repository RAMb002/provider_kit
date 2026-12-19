
part of 'state_builder.dart';

/// Provider.of-style implementation.
///
/// Resolves a Provider-managed [core.StateListenable] directly.
class _StateBuilderOf<P extends core.StateListenable<T>, T>
    extends _CallbackStateBuilderBase<P, T> {
  const _StateBuilderOf({
    super.key,
    required super.builder,
    super.rebuildWhen,
    super.child,
  });
}
