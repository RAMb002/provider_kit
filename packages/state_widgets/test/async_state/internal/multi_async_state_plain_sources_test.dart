import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';
import 'package:state_widgets/src/async_state/internal/multi_async_state_engine.dart';
import 'package:state_widgets/state_widgets.dart';

import '../../helpers/test_sources.dart';

typedef _Value = ({AsyncState<List<String>> items, String query});

/// A plain source that also implements [AsyncOperations], to check that
/// retry and refresh never reach a plain source.
class _PlainOperations extends TestSource<String> implements AsyncOperations {
  _PlainOperations(super.state);

  int refreshCount = 0;

  @override
  Future<void> refresh() async => refreshCount++;

  @override
  Future<void> rebuild() async {}

  @override
  void invalidate() {}
}

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

MultiAsyncStateEngine<T> _engine<T>({
  required MultiStateSource<T> source,
  AsyncPresentationBuilder<T>? builder,
  AsyncPresentationListener<T>? listener,
  ListenWhen<T>? listenWhen,
}) {
  return MultiAsyncStateEngine<T>(
    source: source,
    builder: builder,
    listener: listener,
    listenWhen: listenWhen,
    widgetName: 'MultiAsyncStateEngine',
    child: builder == null ? const SizedBox() : null,
  );
}

AsyncError<List<String>> _error() {
  return AsyncError<List<String>>(StateError('failed'), StackTrace.empty);
}

void main() {
  group('MultiAsyncStateEngine with plain sources', () {
    testWidgets(
      'rebuilds with the value of a plain source while showing data',
      (tester) async {
        final TestAsyncSource<List<String>> items = TestAsyncSource(
          const AsyncData(['apple', 'banana']),
        );
        final TestSource<String> query = TestSource('');
        final List<String> builtQueries = [];

        await tester.pumpWidget(
          _host(
            _engine<_Value>(
              source: () => (items: items.watch, query: query.watch),
              builder: (_, presentation, _) {
                final _Value value = presentation.state.data;
                builtQueries.add(value.query);
                final List<String> matches = value.items.data
                    .where((item) => item.contains(value.query))
                    .toList();
                return Text(matches.join(','));
              },
            ),
          ),
        );

        expect(find.text('apple,banana'), findsOneWidget);

        query.state = 'ban';
        await tester.pump();

        expect(builtQueries, ['', 'ban']);
        expect(find.text('banana'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        items.dispose();
        query.dispose();
      },
    );

    testWidgets('never lets a plain source decide loading or error', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> items = TestAsyncSource(
        const AsyncLoading('Loading'),
      );
      final TestSource<String> query = TestSource('');
      final List<AsyncState<_Value>> builtStates = [];

      await tester.pumpWidget(
        _host(
          _engine<_Value>(
            source: () => (items: items.watch, query: query.watch),
            builder: (_, presentation, _) {
              builtStates.add(presentation.state);
              return const SizedBox();
            },
          ),
        ),
      );

      query.state = 'while loading';
      await tester.pump();

      expect(builtStates, hasLength(1));
      expect(builtStates.single, isA<AsyncLoading<_Value>>());

      items.emit(const AsyncData(['apple']));
      await tester.pump();

      expect(builtStates, hasLength(2));
      expect(builtStates.last.data.query, 'while loading');

      items.emit(_error());
      await tester.pump();
      query.state = 'while failed';
      await tester.pump();

      expect(builtStates, hasLength(3));
      expect(builtStates.last, isA<AsyncError<_Value>>());

      await tester.pumpWidget(const SizedBox());
      items.dispose();
      query.dispose();
    });

    testWidgets('ignores empty data in a plain source', (tester) async {
      final TestAsyncSource<List<String>> items = TestAsyncSource(
        const AsyncData(['apple']),
      );
      final TestSource<List<String>> tags = TestSource(const <String>[]);
      final List<bool> emptyFlags = [];

      await tester.pumpWidget(
        _host(
          _engine<(AsyncState<List<String>>, List<String>)>(
            source: () => (items.watch, tags.watch),
            builder: (_, presentation, _) {
              emptyFlags.add(presentation.isEmpty);
              return const SizedBox();
            },
          ),
        ),
      );

      items.emit(const AsyncData([]));
      await tester.pump();

      expect(emptyFlags, [false, true]);

      await tester.pumpWidget(const SizedBox());
      items.dispose();
      tags.dispose();
    });

    testWidgets('retries and refreshes only the sources of AsyncState', (
      tester,
    ) async {
      final RefreshableAsyncSource<List<String>> items = RefreshableAsyncSource(
        _error(),
      );
      final _PlainOperations query = _PlainOperations('');
      AsyncStatePresentation<_Value>? latest;

      await tester.pumpWidget(
        _host(
          _engine<_Value>(
            source: () => (items: items.watch, query: query.watch),
            builder: (_, presentation, _) {
              latest = presentation;
              return const SizedBox();
            },
          ),
        ),
      );

      latest!.onRetry!();

      items.emit(const AsyncData([]));
      await tester.pump();
      latest!.onRefresh!();

      expect(items.refreshCount, 2);
      expect(query.refreshCount, 0);

      await tester.pumpWidget(const SizedBox());
      items.dispose();
      query.dispose();
    });

    testWidgets('calls the listener on a plain change unless listenWhen '
        'filters it', (tester) async {
      final TestAsyncSource<List<String>> items = TestAsyncSource(
        const AsyncData(['apple']),
      );
      final TestSource<String> query = TestSource('');
      final List<String> allQueries = [];
      final List<String> filteredQueries = [];

      await tester.pumpWidget(
        _host(
          Column(
            children: [
              _engine<_Value>(
                source: () => (items: items.watch, query: query.watch),
                listener: (_, presentation) {
                  allQueries.add(presentation.state.data.query);
                },
              ),
              _engine<_Value>(
                source: () => (items: items.watch, query: query.watch),
                listenWhen: (previous, current) =>
                    previous.items != current.items,
                listener: (_, presentation) {
                  filteredQueries.add(presentation.state.data.query);
                },
              ),
            ],
          ),
        ),
      );

      query.state = 'app';
      await tester.pump();
      items.emit(const AsyncData(['apple', 'apricot']));
      await tester.pump();

      expect(allQueries, ['app', 'app']);
      expect(filteredQueries, ['app']);

      await tester.pumpWidget(const SizedBox());
      items.dispose();
      query.dispose();
    });

    testWidgets('treats a source as plain by its type, not its value', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> items = TestAsyncSource(
        const AsyncData(['apple']),
      );
      final TestSource<Object?> loose = TestSource(const AsyncLoading());
      AsyncState<Object?>? builtState;

      await tester.pumpWidget(
        _host(
          _engine<(AsyncState<List<String>>, Object?)>(
            source: () => (items.watch, loose.watch),
            builder: (_, presentation, _) {
              builtState = presentation.state;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(builtState, isA<AsyncData<Object?>>());

      await tester.pumpWidget(const SizedBox());
      items.dispose();
      loose.dispose();
    });

    testWidgets('moves its subscription when it reads another plain source', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> items = TestAsyncSource(
        const AsyncData(['apple']),
      );
      final TestSource<String> first = TestSource('first');
      final TestSource<String> second = TestSource('second');
      bool readFirst = true;

      await tester.pumpWidget(
        _host(
          _engine<_Value>(
            source: () => (
              items: items.watch,
              query: readFirst ? first.watch : second.watch,
            ),
            builder: (_, presentation, _) =>
                Text(presentation.state.data.query),
          ),
        ),
      );

      expect(first.hasSubscribers, isTrue);
      expect(second.hasSubscribers, isFalse);

      readFirst = false;
      first.state = 'first changed';
      await tester.pump();

      expect(first.hasSubscribers, isFalse);
      expect(second.hasSubscribers, isTrue);
      expect(find.text('second'), findsOneWidget);

      second.state = 'second changed';
      await tester.pump();

      expect(find.text('second changed'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      items.dispose();
      first.dispose();
      second.dispose();
    });
  });
}
