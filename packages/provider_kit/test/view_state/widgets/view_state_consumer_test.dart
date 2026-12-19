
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
  group('ViewStateConsumer', () {
    group('direct constructor', () {
      testWidgets(
        'accepts a ViewStateListenable, builds UI, invokes data listener, and detaches listener',
        (tester) async {
          final listenable = _TestViewStateListenable<String>(
            const DataState<String>('initial'),
          );
          addTearDown(listenable.dispose);

          final receivedData = <String>[];

          const consumerKey = Key('view-state-consumer');
          const childKey = Key('child');

          await tester.pumpWidget(
            _host(
              ViewStateConsumer<String>(
                key: consumerKey,
                listenable: listenable,
                dataBuilder: (_, data, child) {
                  return Column(children: [Text(data), ?child]);
                },
                dataStateListener: (_, data) {
                  receivedData.add(data);
                },
                child: const SizedBox(key: childKey),
              ),
            ),
          );

          expect(find.byKey(consumerKey), findsOneWidget);
          expect(find.text('initial'), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);
          expect(receivedData, isEmpty);
          expect(listenable.hasListeners, isTrue);

          listenable.emit(const DataState<String>('updated'));
          await tester.pump();

          expect(find.text('initial'), findsNothing);
          expect(find.text('updated'), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);
          expect(receivedData, ['updated']);

          await tester.pumpWidget(const SizedBox());

          expect(listenable.hasListeners, isFalse);
        },
      );
    });

    group('ViewStateConsumer.of', () {
      testWidgets(
        'resolves a Provider-owned ViewStateListenable, applies rebuildWhen and listenWhen',
        (tester) async {
          final listenable = _TestViewStateListenable<String>(
            const DataState<String>('initial'),
          );
          addTearDown(listenable.dispose);

          final receivedBuilds = <String>[];
          final receivedListeners = <String>[];

          final rebuildTransitions =
              <(ViewState<String>, ViewState<String>)>[];
          final listenTransitions =
              <(ViewState<String>, ViewState<String>)>[];

          const consumerKey = Key('view-state-consumer');
          const childKey = Key('child');

          await tester.pumpWidget(
            _host(
              ChangeNotifierProvider<_TestViewStateListenable<String>>.value(
                value: listenable,
                child:
                    ViewStateConsumer.of<
                      _TestViewStateListenable<String>,
                      String
                    >(
                      key: consumerKey,
                      rebuildWhen: (previous, current) {
                        rebuildTransitions.add((previous, current));

                        return current is DataState<String> &&
                            current.data != 'ignored';
                      },
                      listenWhen: (previous, current) {
                        listenTransitions.add((previous, current));

                        return current is DataState<String> &&
                            current.data != 'ignored';
                      },
                      dataBuilder: (_, data, child) {
                        receivedBuilds.add(data);

                        return Column(children: [Text(data), ?child]);
                      },
                      dataStateListener: (_, data) {
                        receivedListeners.add(data);
                      },
                      child: const SizedBox(key: childKey),
                    ),
              ),
            ),
          );

          expect(find.byKey(consumerKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);
          expect(receivedBuilds, ['initial']);
          expect(receivedListeners, isEmpty);
          expect(find.text('initial'), findsOneWidget);

          listenable.emit(const DataState<String>('ignored'));
          await tester.pump();

          expect(receivedBuilds, ['initial']);
          expect(receivedListeners, isEmpty);
          expect(find.text('initial'), findsOneWidget);

          listenable.emit(const DataState<String>('from-provider'));
          await tester.pump();

          expect(receivedBuilds, ['initial', 'from-provider']);
          expect(receivedListeners, ['from-provider']);
          expect(find.text('initial'), findsNothing);
          expect(find.text('from-provider'), findsOneWidget);

          expect(rebuildTransitions, hasLength(2));
          expect(rebuildTransitions.first.$1, const DataState<String>('initial'));
          expect(rebuildTransitions.first.$2, const DataState<String>('ignored'));
          expect(
            rebuildTransitions.last.$1,
            const DataState<String>('ignored'),
          );
          expect(
            rebuildTransitions.last.$2,
            const DataState<String>('from-provider'),
          );

          expect(listenTransitions, hasLength(2));
          expect(listenTransitions.first.$2, const DataState<String>('ignored'));
          expect(
            listenTransitions.last.$2,
            const DataState<String>('from-provider'),
          );

          await tester.pumpWidget(const SizedBox());

          expect(listenable.hasListeners, isFalse);
        },
      );

      test('of returns a ViewStateConsumer<T>', () {
        final ViewStateConsumer<String> consumer =
            ViewStateConsumer.of<_TestViewStateListenable<String>, String>(
          dataBuilder: (_, _, _) => const SizedBox(),
          child: const SizedBox(),
        );

        expect(consumer, isA<ViewStateConsumer<String>>());
      });
    });

    group('diagnostics', () {
      test('direct constructor includes every applicable property', () {
        final listenable = _TestViewStateListenable<String>(
          const InitialState<String>(),
        );
        addTearDown(listenable.dispose);

        final widget = ViewStateConsumer<String>(
          listenable: listenable,
          initialBuilder: (_) => const SizedBox(),
          loadingBuilder: (_, _) => const SizedBox(),
          emptyBuilder: (_, _) => const SizedBox(),
          errorBuilder: (_, _) => const SizedBox(),
          dataBuilder: (_, _, _) => const SizedBox(),
          initialStateListener: (_) {},
          loadingStateListener: (_, _) {},
          emptyStateListener: (_, _) {},
          errorStateListener: (_, _) {},
          dataStateListener: (_, _) {},
          rebuildWhen: (_, _) => true,
          listenWhen: (_, _) => true,
          isSliver: true,
          child: const SizedBox(),
        );

        final description = _diagnosticDescription(
          widget.debugFillProperties,
        );

        _expectDiagnosticProperties(description, [
          'listenable',
          'initialBuilder',
          'loadingBuilder',
          'emptyBuilder',
          'errorBuilder',
          'dataBuilder',
          'initialStateListener',
          'loadingStateListener',
          'emptyStateListener',
          'errorStateListener',
          'dataStateListener',
          'rebuildWhen',
          'listenWhen',
          'isSliver',
          'child',
        ]);

        expect(
          description.any(
            (entry) => entry.contains('isSliver') && entry.contains('true'),
          ),
          isTrue,
        );
      });

      test('.of includes every applicable property', () {
        final widget =
            ViewStateConsumer.of<_TestViewStateListenable<String>, String>(
          initialBuilder: (_) => const SizedBox(),
          loadingBuilder: (_, _) => const SizedBox(),
          emptyBuilder: (_, _) => const SizedBox(),
          errorBuilder: (_, _) => const SizedBox(),
          dataBuilder: (_, _, _) => const SizedBox(),
          initialStateListener: (_) {},
          loadingStateListener: (_, _) {},
          emptyStateListener: (_, _) {},
          errorStateListener: (_, _) {},
          dataStateListener: (_, _) {},
          rebuildWhen: (_, _) => true,
          listenWhen: (_, _) => true,
          isSliver: true,
          child: const SizedBox(),
        );

        final description = _diagnosticDescription(
          widget.debugFillProperties,
        );

        _expectDiagnosticProperties(description, [
          'initialBuilder',
          'loadingBuilder',
          'emptyBuilder',
          'errorBuilder',
          'dataBuilder',
          'initialStateListener',
          'loadingStateListener',
          'emptyStateListener',
          'errorStateListener',
          'dataStateListener',
          'rebuildWhen',
          'listenWhen',
          'isSliver',
          'child',
        ]);

        expect(
          description.any(
            (entry) => entry.contains('isSliver') && entry.contains('true'),
          ),
          isTrue,
        );

        // .of resolves its listenable through Provider.
        // It must not report an explicitly supplied listenable.
        expect(
          description.any((entry) => entry.contains('listenable')),
          isFalse,
        );
      });
    });
  });
}
