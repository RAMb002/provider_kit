// ignore_for_file: invalid_use_of_protected_member

import 'package:flutter/foundation.dart'
    show ChangeNotifier, DiagnosticLevel, DiagnosticPropertiesBuilder;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nested/nested.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

class _TestViewStateListenable<T> extends ChangeNotifier
    implements ViewStateListenable<T> {
  _TestViewStateListenable(this._state);

  final ViewState<T> _state;

  @override
  ViewState<T> get state => _state;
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
  group('ViewStateListener.multi', () {
    test(
      'multi returns a ViewStateListener compatible with SingleChildWidget',
      () {
        final ViewStateListener<int> listener = ViewStateListener.multi(
          listenables: () => 0,
          dataStateListener: (_, _) {},
          child: const SizedBox(),
        );

        expect(listener, isA<ViewStateListener<int>>());
        expect(listener, isA<SingleChildWidget>());
      },
    );

    testWidgets('throws AssertionError when child is not specified', (
      tester,
    ) async {
      final listenable = _TestViewStateListenable<String>(
        const DataState<String>('initial'),
      );
      addTearDown(listenable.dispose);

      await tester.pumpWidget(
        _host(ViewStateListener.multi(listenables: () => listenable.watch)),
      );

      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (error) => error.message,
          'message',
          contains('child'),
        ),
      );
    });

    testWidgets(
      'resolves multiple Provider-owned ViewStateListenables through of and forwards the combined data',
      (tester) async {
        final first = _TestViewStateListenable<String>(
          const DataState<String>('first-value'),
        );
        final second = _TestViewStateListenable<int>(const DataState<int>(42));
        addTearDown(first.dispose);
        addTearDown(second.dispose);

        (String, int)? receivedData;

        const listenerKey = Key('multi-view-state-listener');
        const childKey = Key('child');

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_TestViewStateListenable<String>>.value(
              value: first,
              child:
                  ChangeNotifierProvider<_TestViewStateListenable<int>>.value(
                    value: second,
                    child: ViewStateListener.multi(
                      key: listenerKey,
                      listenables: () => (
                        first: of<_TestViewStateListenable<String>>().watch,
                        second: of<_TestViewStateListenable<int>>().watch,
                      ),
                      callListenerOnInit: true,
                      dataStateListener: (_, state) {
                        receivedData = (state.first.data, state.second.data);
                      },
                      child: const SizedBox(key: childKey),
                    ),
                  ),
            ),
          ),
        );

        expect(find.byKey(listenerKey), findsOneWidget);
        expect(find.byKey(childKey), findsOneWidget);
        expect(receivedData, ('first-value', 42));
      },
    );

    group('diagnostics', () {
      test('includes every applicable constructor property', () {
        final widget = ViewStateListener.multi(
          listenables: () => (
            first: const DataState<String>('first'),
            second: const DataState<int>(1),
          ),
          initialStateListener: (_) {},
          loadingStateListener: (_, _) {},
          emptyStateListener: (_, _) {},
          errorStateListener: (_, _) {},
          dataStateListener: (_, _) {},
          listenWhen: (_, _) => true,
          callListenerOnInit: true,
          child: const SizedBox(),
        );

        final description = _diagnosticDescription(widget.debugFillProperties);

        _expectDiagnosticProperties(description, [
          'listenables',
          'initialStateListener',
          'loadingStateListener',
          'emptyStateListener',
          'errorStateListener',
          'dataStateListener',
          'listenWhen',
          'callListenerOnInit',
        ]);

        expect(
          description.any(
            (entry) =>
                entry.contains('callListenerOnInit') && entry.contains('true'),
          ),
          isTrue,
        );
      });
    });
  });
}
