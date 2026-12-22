import 'package:flutter/widgets.dart';
import 'package:state_widgets/state_widgets.dart';

/// Provides a source to the widgets below it, like a dependency-injection
/// package would.
class SourceScope<T> extends InheritedWidget {
  const SourceScope({super.key, required this.source, required super.child});

  final StateSource<T> source;

  /// The source of the nearest scope, which [context] now depends on.
  static StateSource<T> of<T>(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SourceScope<T>>()!.source;
  }

  @override
  bool updateShouldNotify(SourceScope<T> oldWidget) {
    return !identical(source, oldWidget.source);
  }
}

/// Hosts [child] below a [SourceScope] whose source can be swapped.
///
/// [child] is built once by the caller, so swapping the source rebuilds only
/// the widgets that depend on the scope.
class SwappableSourceScope<T> extends StatefulWidget {
  const SwappableSourceScope({
    super.key,
    required this.initialSource,
    required this.child,
  });

  final StateSource<T> initialSource;

  final Widget child;

  @override
  State<SwappableSourceScope<T>> createState() =>
      SwappableSourceScopeState<T>();
}

class SwappableSourceScopeState<T> extends State<SwappableSourceScope<T>> {
  late StateSource<T> _source = widget.initialSource;

  /// Provides [source] instead of the current one.
  void swap(StateSource<T> source) => setState(() => _source = source);

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SourceScope<T>(source: _source, child: widget.child),
    );
  }
}
