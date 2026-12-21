import 'package:async_state/async_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';

/// Shows [state] in an app without any defaults, as a box or a sliver.
Future<void> _pumpState(
  WidgetTester tester,
  AsyncState<List<String>> state, {
  bool isSliver = false,
}) {
  final Widget view = AsyncStateView<List<String>>(
    state: state,
    isSliver: isSliver,
    dataBuilder: (_, data, _) => const SizedBox(),
  );

  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: isSliver ? CustomScrollView(slivers: [view]) : view),
    ),
  );
}

/// Finds [matching] inside a [Center].
Finder _centered(Finder matching) {
  return find.descendant(of: find.byType(Center), matching: matching);
}

void main() {
  group('Built-in state widgets', () {
    testWidgets('initial shows nothing', (tester) async {
      await _pumpState(tester, const AsyncInitial());

      final SizedBox box = tester.widget(
        find.descendant(
          of: find.byType(AsyncStateView<List<String>>),
          matching: find.byType(SizedBox),
        ),
      );
      expect(box.width, 0);
      expect(box.height, 0);
    });

    testWidgets('loading shows a centered progress indicator and the message '
        'below it', (tester) async {
      await _pumpState(tester, const AsyncLoading('Loading...', 0.4));

      final Finder indicator = _centered(
        find.byType(CircularProgressIndicator),
      );
      expect(tester.widget<CircularProgressIndicator>(indicator).value, 0.4);
      expect(
        tester.getTopLeft(_centered(find.text('Loading...'))).dy,
        greaterThan(tester.getBottomLeft(indicator).dy),
      );
    });

    for (final String? message in [null, '  ']) {
      testWidgets('loading shows only the indicator for the message '
          '${message == null ? 'null' : 'blank'}', (tester) async {
        await _pumpState(tester, AsyncLoading(message));

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.byType(Text), findsNothing);
      });
    }

    testWidgets('error shows a message and a retry button that retries', (
      tester,
    ) async {
      int retries = 0;

      await _pumpState(
        tester,
        AsyncError(
          StateError('error'),
          StackTrace.empty,
          errorInfo: const ErrorInfo(message: 'Could not load'),
          onRetry: () => retries++,
        ),
      );

      expect(_centered(find.byIcon(Icons.error_outline_rounded)), findsOne);
      expect(_centered(find.text('Could not load')), findsOne);

      await tester.tap(find.text('Retry'));

      expect(retries, 1);
    });

    testWidgets('error shows no button when it cannot be retried', (
      tester,
    ) async {
      await _pumpState(
        tester,
        AsyncError(StateError('error'), StackTrace.empty),
      );

      expect(find.text('Bad state: error'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('error shows "Something went wrong" for a blank message', (
      tester,
    ) async {
      await _pumpState(
        tester,
        AsyncError(
          StateError('error'),
          StackTrace.empty,
          errorInfo: const ErrorInfo(message: ' '),
        ),
      );

      expect(find.text('Something went wrong'), findsOneWidget);
    });

    testWidgets('empty data shows a message and a refresh button that '
        'refreshes', (tester) async {
      int refreshes = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) =>
                context.emptyStateWidget(context, () => refreshes++, false),
          ),
        ),
      );

      expect(_centered(find.byIcon(Icons.inbox_outlined)), findsOne);
      expect(_centered(find.text('No data found')), findsOne);

      await tester.tap(find.text('Refresh'));

      expect(refreshes, 1);
    });

    testWidgets('empty data shows no button when it cannot be refreshed', (
      tester,
    ) async {
      await _pumpState(tester, const AsyncData([]));

      expect(find.text('No data found'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('as slivers, fill the remaining space', (tester) async {
      await _pumpState(tester, const AsyncInitial(), isSliver: true);
      expect(find.byType(SliverFillRemaining), findsNothing);

      for (final AsyncState<List<String>> state in [
        const AsyncLoading(),
        AsyncError(StateError('error'), StackTrace.empty),
        const AsyncData([]),
      ]) {
        await _pumpState(tester, state, isSliver: true);

        expect(
          find.descendant(
            of: find.byType(SliverFillRemaining),
            matching: find.byType(Center),
          ),
          findsWidgets,
        );
      }
    });
  });
}
