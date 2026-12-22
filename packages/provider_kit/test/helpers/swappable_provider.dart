import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Wraps [child] in the [Directionality] that `Text` needs.
Widget host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

/// Provides a [P] above a [child] that's built once, and swaps it on demand.
///
/// Swapping rebuilds only this widget and the provider, so whatever reacts
/// in [child] does so through its dependency on the provider.
class SwappableProvider<P extends ChangeNotifier> extends StatefulWidget {
  const SwappableProvider({
    super.key,
    required this.initialValue,
    required this.child,
    this.listenable = false,
  });

  /// The object provided first.
  final P initialValue;

  /// Whether to provide it through `ListenableProvider` instead of
  /// `ChangeNotifierProvider`.
  final bool listenable;

  final Widget child;

  @override
  State<SwappableProvider<P>> createState() => SwappableProviderState<P>();
}

class SwappableProviderState<P extends ChangeNotifier>
    extends State<SwappableProvider<P>> {
  late P _value = widget.initialValue;

  /// The object provided now.
  P get value => _value;

  /// Provides [value] instead of the current object.
  void swap(P value) => setState(() => _value = value);

  @override
  Widget build(BuildContext context) {
    if (widget.listenable) {
      return ListenableProvider<P>.value(value: _value, child: widget.child);
    }

    return ChangeNotifierProvider<P>.value(value: _value, child: widget.child);
  }
}
