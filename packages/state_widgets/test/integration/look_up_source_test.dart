import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/src/integration/look_up_source.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

typedef _Selector<T> = bool Function(T provided);

/// Provides an object like the `provider` package does: a context reads it
/// without depending on it, or selects from it. A selection lasts until the
/// provider announces a change that rebuilds the context.
class _Provided<T extends Object> extends InheritedWidget {
  const _Provided({required this.value, required super.child});

  final T value;

  static T read<T extends Object>(BuildContext context) {
    return context.getInheritedWidgetOfExactType<_Provided<T>>()!.value;
  }

  static void select<T extends Object>(
    BuildContext context,
    _Selector<T> selector,
  ) {
    context.dependOnInheritedWidgetOfExactType<_Provided<T>>(aspect: selector);
  }

  @override
  bool updateShouldNotify(_Provided<T> oldWidget) => true;

  @override
  InheritedElement createElement() => _ProvidedElement<T>(this);
}

class _ProvidedElement<T extends Object> extends InheritedElement {
  _ProvidedElement(_Provided<T> super.widget);

  @override
  void updateDependencies(Element dependent, Object? aspect) {
    final _Selector<T> selector = aspect! as _Selector<T>;
    final List<_Selector<T>> selectors =
        getDependencies(dependent) as List<_Selector<T>>? ?? [];

    setDependencies(dependent, [...selectors, selector]);
  }

  @override
  void notifyDependent(_Provided<T> oldWidget, Element dependent) {
    final T value = (widget as _Provided<T>).value;
    final List<_Selector<T>> selectors =
        getDependencies(dependent)! as List<_Selector<T>>;

    // Every selector returned true when it was registered.
    if (selectors.every((selector) => selector(value))) return;

    setDependencies(dependent, <_Selector<T>>[]);
    super.notifyDependent(oldWidget, dependent);
  }
}

/// Provides a value that can be replaced, or announced again unchanged.
class _Provider<T extends Object> extends StatefulWidget {
  const _Provider({super.key, required this.initial, required this.child});

  final T initial;

  final Widget child;

  @override
  State<_Provider<T>> createState() => _ProviderState<T>();
}

class _ProviderState<T extends Object> extends State<_Provider<T>> {
  late T _value = widget.initial;

  void replace(T value) => setState(() => _value = value);

  void announce() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: _Provided<T>(value: _value, child: widget.child),
    );
  }
}

/// What a package such as provider_kit adds to its contexts.
extension _SourceContext on BuildContext {
  P source<P extends Object>() {
    return lookUpSource<P>(
      this,
      read: _Provided.read<P>,
      select: _Provided.select<P>,
    );
  }
}

void main() {
  group('lookUpSource in a build', () {
    testWidgets('rebuilds only when the object is replaced', (tester) async {
      final GlobalKey<_ProviderState<CounterSource>> provider = GlobalKey();
      final CounterSource first = CounterSource(1);
      final CounterSource second = CounterSource(2);
      final List<CounterSource> found = [];

      await tester.pumpWidget(
        _Provider<CounterSource>(
          key: provider,
          initial: first,
          child: Builder(
            builder: (context) {
              found.add(context.source<CounterSource>());
              return const SizedBox();
            },
          ),
        ),
      );
      expect(found, [same(first)]);

      provider.currentState!.announce();
      await tester.pump();
      expect(found, [same(first)]);

      provider.currentState!.replace(second);
      await tester.pump();
      expect(found, [same(first), same(second)]);

      provider.currentState!.announce();
      await tester.pump();
      expect(found, [same(first), same(second)]);
    });

    testWidgets('works in the builder of a LayoutBuilder', (tester) async {
      final CounterSource counter = CounterSource(1);
      late CounterSource found;

      await tester.pumpWidget(
        _Provider<CounterSource>(
          initial: counter,
          child: LayoutBuilder(
            builder: (context, constraints) {
              found = context.source<CounterSource>();
              return const SizedBox();
            },
          ),
        ),
      );

      expect(found, same(counter));
    });

    testWidgets('asserts outside a build, before looking anything up', (
      tester,
    ) async {
      await tester.pumpWidget(const SizedBox());
      final BuildContext context = tester.element(find.byType(SizedBox));
      int lookups = 0;

      expect(
        () => lookUpSource<CounterSource>(
          context,
          read: (_) {
            lookups++;
            return CounterSource();
          },
          select: (_, _) => lookups++,
        ),
        throwsA(
          isA<AssertionError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('context.source<CounterSource>() was called outside'),
              contains('context.read<CounterSource>()'),
            ),
          ),
        ),
      );
      expect(lookups, 0);
    });

    testWidgets('passes on the error of a failed lookup', (tester) async {
      final StateError error = StateError('Nothing provides it.');

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            lookUpSource<CounterSource>(
              context,
              read: (_) => throw error,
              select: (_, _) => fail('Selected after a failed lookup.'),
            );
            return const SizedBox();
          },
        ),
      );

      expect(tester.takeException(), same(error));
    });
  });

  group('lookUpSource in a state widget', () {
    testWidgets('makes a source callback follow a replacement', (tester) async {
      final GlobalKey<_ProviderState<CounterSource>> provider = GlobalKey();
      final CounterSource first = CounterSource(1);
      final CounterSource second = CounterSource(20);

      await tester.pumpWidget(
        _Provider<CounterSource>(
          key: provider,
          initial: first,
          child: StateBuilder<int>(
            source: (context) => context.source<CounterSource>(),
            builder: (_, count, _) => Text('$count'),
          ),
        ),
      );
      expect(find.text('1'), findsOneWidget);

      provider.currentState!.replace(second);
      await tester.pump();
      expect(find.text('20'), findsOneWidget);
      expect(first.subscriberCount, 0);

      second.increment();
      await tester.pump();
      expect(find.text('21'), findsOneWidget);
    });

    testWidgets('works in a .combine callback, also outside a build', (
      tester,
    ) async {
      final GlobalKey<_ProviderState<CounterSource>> provider = GlobalKey();
      final TestSource<bool> showsCount = TestSource<bool>(true);
      final CounterSource first = CounterSource(1);
      final CounterSource second = CounterSource(20);
      final CounterSource third = CounterSource(300);
      final List<int> built = [];
      int runs = 0;

      await tester.pumpWidget(
        _Provider<CounterSource>(
          key: provider,
          initial: first,
          child: StateBuilder<int>.combine(
            source: (context) {
              runs++;
              return showsCount.watch
                  ? context.source<CounterSource>().watch
                  : -1;
            },
            builder: (_, count, _) {
              built.add(count);
              return const SizedBox();
            },
          ),
        ),
      );

      // This runs the callback outside a build.
      first.increment();
      await tester.pump();
      expect(built, [1, 2]);

      provider.currentState!.replace(second);
      await tester.pump();
      expect(built, [1, 2, 20]);
      expect(first.subscriberCount, 0);

      // Once the callback stops reading the counter, replacing it is no
      // longer a change.
      showsCount.state = false;
      await tester.pump();
      expect(built, [1, 2, 20, -1]);

      final int runsBefore = runs;
      provider.currentState!.replace(third);
      await tester.pump();
      expect(runs, runsBefore);
      expect(built, [1, 2, 20, -1]);

      showsCount.state = true;
      await tester.pump();
      expect(built, [1, 2, 20, -1, 300]);
    });
  });
}
