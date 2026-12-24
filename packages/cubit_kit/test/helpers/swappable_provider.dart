import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Wraps [child] in the [Directionality] that `Text` needs.
Widget host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

/// Provides a [B] above a [child] that is built once, and swaps it on demand.
///
/// Swapping rebuilds only this widget and the provider, so whatever reacts in
/// [child] does so through its dependency on the provider.
class SwappableProvider<B extends BlocBase<Object?>> extends StatefulWidget {
  const SwappableProvider({
    super.key,
    required this.initialValue,
    required this.child,
  });

  final B initialValue;
  final Widget child;

  @override
  State<SwappableProvider<B>> createState() => SwappableProviderState<B>();
}

class SwappableProviderState<B extends BlocBase<Object?>>
    extends State<SwappableProvider<B>> {
  late B _value = widget.initialValue;

  /// Provides [value] instead of the current object.
  void swap(B value) => setState(() => _value = value);

  @override
  Widget build(BuildContext context) {
    return BlocProvider<B>.value(value: _value, child: widget.child);
  }
}
