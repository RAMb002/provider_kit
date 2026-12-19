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
  group('ViewStateListener', () {
    testWidgets(
      'direct constructor accepts a ViewStateListenable and renders child',
      (tester) async {
        final listenable = _TestViewStateListenable<String>(
          const InitialState<String>(),
        );
        addTearDown(listenable.dispose);

        await tester.pumpWidget(
          _host(
            ViewStateListener<String>(
              key: const Key('view-state-listener'),
              listenable: listenable,
              child: const SizedBox(key: Key('child')),
            ),
          ),
        );

        expect(find.byKey(const Key('view-state-listener')), findsOneWidget);
        expect(find.byKey(const Key('child')), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        expect(listenable.hasListeners, isFalse);
      },
    );

    testWidgets('throws AssertionError when child is not specified', (
      tester,
    ) async {
      final listenable = _TestViewStateListenable<String>(
        const InitialState<String>(),
      );
      addTearDown(listenable.dispose);

      await tester.pumpWidget(
        _host(ViewStateListener<String>(listenable: listenable)),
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

    testWidgets('forwards callbacks and their state details', (tester) async {
      final listenable = _TestViewStateListenable<String>(
        const InitialState<String>(),
      );
      addTearDown(listenable.dispose);

      LoadingStateDetails? loadingDetails;
      EmptyStateDetails? emptyDetails;
      ErrorStateDetails? errorDetails;
      String? capturedData;

      final error = StateError('Request failed');
      final stackTrace = StackTrace.current;
      const errorInfo = ErrorInfo(
        message: 'Something went wrong',
        code: 'request_failed',
      );

      var refreshCalls = 0;
      var retryCalls = 0;

      await tester.pumpWidget(
        _host(
          ViewStateListener<String>(
            listenable: listenable,
            loadingStateListener: (_, details) {
              loadingDetails = details;
            },
            emptyStateListener: (_, details) {
              emptyDetails = details;
            },
            errorStateListener: (_, details) {
              errorDetails = details;
            },
            dataStateListener: (_, data) {
              capturedData = data;
            },
            child: const SizedBox(),
          ),
        ),
      );

      listenable.emit(const LoadingState<String>('Loading...', 0.5));
      await tester.pump();

      expect(loadingDetails?.message, 'Loading...');
      expect(loadingDetails?.progress, 0.5);

      listenable.emit(
        EmptyState<String>('No items found', () => refreshCalls++),
      );
      await tester.pump();

      expect(emptyDetails?.message, 'No items found');
      expect(emptyDetails?.onRefresh, isNotNull);

      emptyDetails!.onRefresh!();
      expect(refreshCalls, 1);

      listenable.emit(
        ErrorState<String>(
          error,
          stackTrace,
          errorInfo: errorInfo,
          onRetry: () => retryCalls++,
        ),
      );
      await tester.pump();

      expect(errorDetails?.errorInfo, same(errorInfo));
      expect(errorDetails?.error, same(error));
      expect(errorDetails?.stackTrace, same(stackTrace));
      expect(errorDetails?.onRetry, isNotNull);

      errorDetails!.onRetry!();
      expect(retryCalls, 1);

      listenable.emit(const DataState<String>('Loaded data'));
      await tester.pump();

      expect(capturedData, 'Loaded data');
    });

    testWidgets('forwards listenWhen and callListenerOnInit', (tester) async {
      final listenable = _TestViewStateListenable<String>(
        const DataState<String>('initial'),
      );
      addTearDown(listenable.dispose);

      final receivedStates = <String>[];
      final transitions = <(ViewState<String>, ViewState<String>)>[];

      await tester.pumpWidget(
        _host(
          ViewStateListener<String>(
            listenable: listenable,
            callListenerOnInit: true,
            listenWhen: (previous, current) {
              transitions.add((previous, current));
              return current is DataState<String> && current.data != 'ignored';
            },
            dataStateListener: (_, data) => receivedStates.add(data),
            child: const SizedBox(),
          ),
        ),
      );

      expect(receivedStates, ['initial']);

      listenable.emit(const DataState<String>('ignored'));
      await tester.pump();

      expect(receivedStates, ['initial']);

      listenable.emit(const DataState<String>('accepted'));
      await tester.pump();

      expect(receivedStates, ['initial', 'accepted']);
      expect(transitions, hasLength(2));
      expect(transitions.first.$1, const DataState<String>('initial'));
      expect(transitions.first.$2, const DataState<String>('ignored'));
      expect(transitions.last.$1, const DataState<String>('ignored'));
      expect(transitions.last.$2, const DataState<String>('accepted'));
    });

    testWidgets(
      'ViewStateListener.of resolves a provided ViewStateListenable',
      (tester) async {
        final listenable = _TestViewStateListenable<String>(
          const InitialState<String>(),
        );
        addTearDown(listenable.dispose);

        final receivedStates = <String>[];
        final transitions = <(ViewState<String>, ViewState<String>)>[];

        const listenerKey = Key('view-state-listener');
        const childKey = Key('child');

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_TestViewStateListenable<String>>.value(
              value: listenable,
              child:
                  ViewStateListener.of<
                    _TestViewStateListenable<String>,
                    String
                  >(
                    key: listenerKey,
                    listenWhen: (previous, current) {
                      transitions.add((previous, current));
                      return current is DataState<String> &&
                          current.data != 'ignored';
                    },
                    dataStateListener: (_, data) => receivedStates.add(data),
                    child: const SizedBox(key: childKey),
                  ),
            ),
          ),
        );

        expect(find.byKey(listenerKey), findsOneWidget);
        expect(find.byKey(childKey), findsOneWidget);
        expect(receivedStates, isEmpty);

        listenable.emit(const DataState<String>('ignored'));
        await tester.pump();

        expect(receivedStates, isEmpty);

        listenable.emit(const DataState<String>('from-provider'));
        await tester.pump();

        expect(receivedStates, ['from-provider']);
        expect(transitions, hasLength(2));

        await tester.pumpWidget(const SizedBox());
        expect(listenable.hasListeners, isFalse);
      },
    );

    test(
      'of returns a ViewStateListener compatible with SingleChildWidget',
      () {
        final ViewStateListener<String> listener =
            ViewStateListener.of<_TestViewStateListenable<String>, String>(
              dataStateListener: (_, _) {},
              child: const SizedBox(),
            );

        expect(listener, isA<ViewStateListener<String>>());
        expect(listener, isA<SingleChildWidget>());
      },
    );

    group('diagnostics', () {
      test('direct constructor includes every applicable property', () {
        final listenable = _TestViewStateListenable<String>(
          const InitialState<String>(),
        );
        addTearDown(listenable.dispose);

        final widget = ViewStateListener<String>(
          listenable: listenable,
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
          'listenable',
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

      test('.of includes every applicable property', () {
        final widget =
            ViewStateListener.of<_TestViewStateListenable<String>, String>(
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
