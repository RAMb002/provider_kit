// ignore_for_file: invalid_use_of_protected_member

import 'package:flutter/foundation.dart'
    show ChangeNotifier, DiagnosticLevel, DiagnosticPropertiesBuilder;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

class _TestViewStateListenable<T> extends ChangeNotifier
    implements ViewStateListenable<T> {
  _TestViewStateListenable(this._state);

  ViewState<T> _state;

  @override
  ViewState<T> get state => _state;

  void emit(ViewState<T> state) {
    _state = state;
    notifyListeners();
  }
}

List<String> _diagnosticDescription(
  void Function(DiagnosticPropertiesBuilder) debugFillProperties,
) {
  final builder = DiagnosticPropertiesBuilder();
  debugFillProperties(builder);

  return builder.properties
      .where((node) => !node.isFiltered(DiagnosticLevel.info))
      .map((node) => node.toString())
      .toList();
}

void _expectDiagnosticProperties(
  List<String> description,
  Iterable<String> expectedProperties,
) {
  for (final property in expectedProperties) {
    expect(
      description.any((entry) => entry.contains(property)),
      isTrue,
      reason:
          'Expected diagnostics to contain "$property".\n'
          'Actual diagnostics:\n${description.join('\n')}',
    );
  }
}

void main() {
  group('ViewStateBuilder.multi', () {
    test('multi returns a ViewStateBuilder', () {
      final ViewStateBuilder<int> builder = ViewStateBuilder.multi(
        listenables: () => 0,
        dataBuilder: (_, _, _) => const SizedBox(),
        child: const SizedBox(),
      );

      expect(builder, isA<ViewStateBuilder<int>>());
    });

    testWidgets(
      'resolves multiple Provider-owned ViewStateListenables through of and builds combined data',
      (tester) async {
        final first = _TestViewStateListenable<String>(
          const DataState<String>('first-value'),
        );
        final second = _TestViewStateListenable<int>(const DataState<int>(42));
        addTearDown(first.dispose);
        addTearDown(second.dispose);

        final receivedData = <(String, int)>[];

        const builderKey = Key('multi-view-state-builder');
        const childKey = Key('child');

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_TestViewStateListenable<String>>.value(
              value: first,
              child:
                  ChangeNotifierProvider<_TestViewStateListenable<int>>.value(
                    value: second,
                    child: ViewStateBuilder.multi(
                      key: builderKey,
                      listenables: () => (
                        first: of<_TestViewStateListenable<String>>().watch,
                        second: of<_TestViewStateListenable<int>>().watch,
                      ),
                      dataBuilder: (_, state, child) {
                        final data = (state.first.data, state.second.data);

                        receivedData.add(data);

                        return Column(
                          children: [
                            Text(data.$1),
                            Text(data.$2.toString()),
                            ?child,
                          ],
                        );
                      },
                      child: const SizedBox(key: childKey),
                    ),
                  ),
            ),
          ),
        );

        expect(find.byKey(builderKey), findsOneWidget);
        expect(find.byKey(childKey), findsOneWidget);
        expect(receivedData, [('first-value', 42)]);
        expect(find.text('first-value'), findsOneWidget);
        expect(find.text('42'), findsOneWidget);

        first.emit(const DataState<String>('updated-first'));
        await tester.pump();

        expect(receivedData, [('first-value', 42), ('updated-first', 42)]);
        expect(find.text('updated-first'), findsOneWidget);

        second.emit(const DataState<int>(100));
        await tester.pump();

        expect(receivedData, [
          ('first-value', 42),
          ('updated-first', 42),
          ('updated-first', 100),
        ]);
        expect(find.text('100'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());

        expect(first.hasListeners, isFalse);
        expect(second.hasListeners, isFalse);
      },
    );

    group('diagnostics', () {
      test('includes every applicable constructor property', () {
        final widget = ViewStateBuilder.multi(
          listenables: () => (
            first: const DataState<String>('first'),
            second: const DataState<int>(1),
          ),
          initialBuilder: (_) => const SizedBox(),
          loadingBuilder: (_, _) => const SizedBox(),
          emptyBuilder: (_, _) => const SizedBox(),
          errorBuilder: (_, _) => const SizedBox(),
          dataBuilder: (_, _, _) => const SizedBox(),
          rebuildWhen: (_, _) => true,
          isSliver: true,
          child: const SizedBox(),
        );

        final description = _diagnosticDescription(widget.debugFillProperties);

        _expectDiagnosticProperties(description, [
          'listenables',
          'initialBuilder',
          'loadingBuilder',
          'emptyBuilder',
          'errorBuilder',
          'dataBuilder',
          'rebuildWhen',
          'isSliver',
          'child',
        ]);

        expect(
          description.any(
            (entry) => entry.contains('isSliver') && entry.contains('true'),
          ),
          isTrue,
        );

        // .multi uses listenables rather than a single explicit listenable.
        expect(
          description.any(
            (entry) =>
                entry.contains('listenable') && !entry.contains('listenables'),
          ),
          isFalse,
        );
      });
    });
  });
}
