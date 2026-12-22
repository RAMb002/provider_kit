import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

typedef _Catalog = ({List<String> products, String query});

const _Catalog _emptyCatalog = (products: <String>[], query: '');
const _Catalog _fullCatalog = (products: <String>['apple'], query: 'zzz');

bool _hasNoProducts(_Catalog catalog) => catalog.products.isEmpty;

typedef _WidgetFactory = Widget Function(
  ReloadableAsyncSource<_Catalog> source,
  void Function(VoidCallback? onReload) capture,
);

final Map<String, _WidgetFactory> _widgets = {
  'AsyncStateBuilder': (source, capture) => AsyncStateBuilder<_Catalog>(
    source: (_) => source,
    emptyWhen: _hasNoProducts,
    emptyBuilder: (_, onReload) {
      capture(onReload);
      return const SizedBox();
    },
    dataBuilder: (_, _, _) => const SizedBox(),
  ),
  'AsyncStateListener': (source, capture) => AsyncStateListener<_Catalog>(
    source: (_) => source,
    emptyWhen: _hasNoProducts,
    onEmpty: (_, onReload) => capture(onReload),
    child: const SizedBox(),
  ),
  'AsyncStateConsumer emptyBuilder': (source, capture) =>
      AsyncStateConsumer<_Catalog>(
        source: (_) => source,
        emptyWhen: _hasNoProducts,
        emptyBuilder: (_, onReload) {
          capture(onReload);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
      ),
  'AsyncStateConsumer onEmpty': (source, capture) =>
      AsyncStateConsumer<_Catalog>(
        source: (_) => source,
        emptyWhen: _hasNoProducts,
        onEmpty: (_, onReload) => capture(onReload),
        dataBuilder: (_, _, _) => const SizedBox(),
      ),
};

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

Widget _view<T>(AsyncState<T> state, {EmptyWhen<T>? emptyWhen}) {
  return _host(
    AsyncStateView<T>(
      state: state,
      emptyWhen: emptyWhen,
      emptyBuilder: (_, _) => const Text('empty'),
      dataBuilder: (_, _, _) => const Text('data'),
    ),
  );
}

Matcher _throwsEmptyWhenAssertion() {
  return throwsA(
    isA<AssertionError>().having(
      (error) => error.message,
      'message',
      'emptyWhen is never used when handleEmpty is false.',
    ),
  );
}

List<String> _describe(Widget widget) {
  final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
  widget.debugFillProperties(builder);

  return builder.properties
      .where((node) => !node.isFiltered(DiagnosticLevel.info))
      .map((node) => node.toString())
      .toList();
}

void main() {
  group('emptyWhen', () {
    testWidgets('decides emptiness for data of any type', (tester) async {
      await tester.pumpWidget(
        _view(const AsyncData(_emptyCatalog), emptyWhen: _hasNoProducts),
      );
      expect(find.text('empty'), findsOneWidget);

      await tester.pumpWidget(
        _view(const AsyncData(_fullCatalog), emptyWhen: _hasNoProducts),
      );
      expect(find.text('data'), findsOneWidget);
    });

    testWidgets('replaces the default rule', (tester) async {
      await tester.pumpWidget(
        _view<List<int>>(const AsyncData([]), emptyWhen: (_) => false),
      );

      expect(find.text('data'), findsOneWidget);
    });

    testWidgets('only runs for data', (tester) async {
      final List<_Catalog> checked = [];

      bool emptyWhen(_Catalog catalog) {
        checked.add(catalog);
        return false;
      }

      await tester.pumpWidget(
        _view<_Catalog>(const AsyncLoading(), emptyWhen: emptyWhen),
      );
      await tester.pumpWidget(
        _view<_Catalog>(
          AsyncError(StateError('failed'), StackTrace.empty),
          emptyWhen: emptyWhen,
        ),
      );
      await tester.pumpWidget(
        _view<_Catalog>(const AsyncData(_fullCatalog), emptyWhen: emptyWhen),
      );

      expect(checked, [_fullCatalog]);
    });

    for (final MapEntry<String, _WidgetFactory> widget in _widgets.entries) {
      testWidgets('${widget.key} sends what it decides to the empty '
          'callback, with a reload', (tester) async {
        final ReloadableAsyncSource<_Catalog> source = ReloadableAsyncSource(
          const AsyncData(_fullCatalog),
        );
        final List<VoidCallback?> captured = [];

        await tester.pumpWidget(_host(widget.value(source, captured.add)));

        expect(captured, isEmpty);

        source.emit(const AsyncData(_emptyCatalog));
        await tester.pump();

        expect(captured, hasLength(1));

        captured.single!();

        expect(source.rebuildCount, 1);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      });
    }

    test('asserts when given with handleEmpty false', () {
      final TestAsyncSource<_Catalog> source = TestAsyncSource();

      Widget dataBuilder(BuildContext context, Object? data, Widget? child) {
        return const SizedBox();
      }

      expect(
        () => AsyncStateBuilder<_Catalog>(
          source: (_) => source,
          handleEmpty: false,
          emptyWhen: _hasNoProducts,
          dataBuilder: dataBuilder,
        ),
        _throwsEmptyWhenAssertion(),
      );
      expect(
        () => AsyncStateConsumer<_Catalog>(
          source: (_) => source,
          handleEmpty: false,
          emptyWhen: _hasNoProducts,
          dataBuilder: dataBuilder,
        ),
        _throwsEmptyWhenAssertion(),
      );
      expect(
        () => AsyncStateView<_Catalog>(
          state: const AsyncData(_emptyCatalog),
          handleEmpty: false,
          emptyWhen: _hasNoProducts,
          dataBuilder: dataBuilder,
        ),
        _throwsEmptyWhenAssertion(),
      );
    });

    test('appears in the diagnostics of each widget', () {
      final TestAsyncSource<_Catalog> source = TestAsyncSource();

      expect(
        _describe(
          AsyncStateBuilder<_Catalog>(
            source: (_) => source,
            emptyWhen: _hasNoProducts,
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
        contains('has emptyWhen'),
      );
      expect(
        _describe(
          AsyncStateListener<_Catalog>(
            source: (_) => source,
            emptyWhen: _hasNoProducts,
          ),
        ),
        contains('has emptyWhen'),
      );
      expect(
        _describe(
          AsyncStateConsumer<_Catalog>(
            source: (_) => source,
            emptyWhen: _hasNoProducts,
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
        contains('has emptyWhen'),
      );
    });
  });
}
