import 'package:change_notifier_kit/change_notifier_kit.dart'
    as core
    show StateListenable;
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/src/state/type_defs/state_callbacks.dart';

/// Resolves a [core.StateListenable] from an explicit listenable or Provider.
///
/// When resolving through Provider, tracks the selected listenable's identity
/// so the builder is updated when the provided listenable is replaced.
///
/// State changes within the listenable are handled by ChangeNotifierKit.
class ProviderResolver<P extends Object, T> extends StatelessWidget {
  const ProviderResolver({
    super.key,
    this.listenable,
    this.selector,
    required this.builder,
  });

  /// An explicitly supplied listenable.
  ///
  /// When provided, Provider resolution is bypassed.
  final core.StateListenable<T>? listenable;

  /// Selects a listenable from the Provider-managed object.
  ///
  /// When omitted, the provided object itself must implement
  /// [core.StateListenable].
  final SelectStateListenable<P, T>? selector;

  /// Builds with the resolved listenable.
  final Widget Function(
    BuildContext context,
    core.StateListenable<T> listenable,
  )
  builder;

  @override
  Widget build(BuildContext context) {
    final directListenable = listenable;

    if (directListenable != null) {
      return builder(context, directListenable);
    }

    final SelectStateListenable<P, T> resolve =
        selector ?? (P provider) => provider as core.StateListenable<T>;

    final core.StateListenable<T> resolved = resolve(context.read<P>());

    // Track replacement of the resolved listenable.
    context.select<P, bool>(
      (provider) => identical(resolve(provider), resolved),
    );

    return builder(context, resolved);
  }
}
