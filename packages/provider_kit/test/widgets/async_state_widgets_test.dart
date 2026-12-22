import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider_kit/provider_kit.dart';

import '../helpers/swappable_provider.dart';
import '../helpers/test_notifiers.dart';

typedef _CatalogKey = GlobalKey<SwappableProviderState<CatalogNotifier>>;

/// Builds the widget under test, looking the catalog up through
/// `context.source`. It reports the data it builds to [built] and the data
/// it hears to [heard].
typedef _WidgetFactory = Widget Function(
  List<List<String>> built,
  List<List<String>> heard,
);

final List<({String name, _WidgetFactory build})> _widgets = [
  (
    name: 'AsyncStateBuilder',
    build: (built, heard) => AsyncStateBuilder(
      source: (context) => context.source<CatalogNotifier>(),
      dataBuilder: (_, items, _) {
        built.add(items);
        return const SizedBox();
      },
      loadingBuilder: (_, _) => const SizedBox(),
    ),
  ),
  (
    name: 'AsyncStateListener',
    build: (built, heard) => AsyncStateListener(
      source: (context) => context.source<CatalogNotifier>(),
      onData: (_, items) => heard.add(items),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'AsyncStateConsumer',
    build: (built, heard) => AsyncStateConsumer(
      source: (context) => context.source<CatalogNotifier>(),
      dataBuilder: (_, items, _) {
        built.add(items);
        return const SizedBox();
      },
      loadingBuilder: (_, _) => const SizedBox(),
      onData: (_, items) => heard.add(items),
    ),
  ),
];

void main() {
  for (final (:String name, :_WidgetFactory build) in _widgets) {
    final bool builds = !name.startsWith('AsyncStateListener');
    final bool hears = !name.startsWith('AsyncStateBuilder');

    testWidgets('$name follows a provider swap without a listener call', (
      tester,
    ) async {
      final _CatalogKey provider = GlobalKey();
      final CatalogNotifier shoes = CatalogNotifier(['Shoes']);
      final CatalogNotifier hats = CatalogNotifier(['Hats']);
      final List<List<String>> built = [];
      final List<List<String>> heard = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<CatalogNotifier>(
            key: provider,
            initialValue: shoes,
            child: build(built, heard),
          ),
        ),
      );
      // Both catalogs finished their initial build before the widget
      // subscribed, so the widget starts from the shoes, and hears changes.
      shoes.emit(['Shoes, updated']);
      await tester.pump();

      provider.currentState!.swap(hats);
      await tester.pump();

      expect(
        built,
        builds
            ? [
                ['Shoes'],
                ['Shoes, updated'],
                ['Hats'],
              ]
            : isEmpty,
      );
      expect(
        heard,
        hears
            ? [
                ['Shoes, updated'],
              ]
            : isEmpty,
      );
      expect(shoes.subscriberCount, 0);
      expect(hats.subscriberCount, 1);

      shoes.emit(['Shoes, stale']);
      hats.emit(['Hats, new']);
      await tester.pump();

      expect(
        built,
        builds
            ? [
                ['Shoes'],
                ['Shoes, updated'],
                ['Hats'],
                ['Hats, new'],
              ]
            : isEmpty,
      );
      expect(
        heard,
        hears
            ? [
                ['Shoes, updated'],
                ['Hats, new'],
              ]
            : isEmpty,
      );

      await tester.pumpWidget(const SizedBox());

      expect(hats.subscriberCount, 0);

      shoes.dispose();
      hats.dispose();
    });
  }

  group('An async state widget with context.source', () {
    testWidgets('reloads the notifier it moved to from its empty view', (
      tester,
    ) async {
      final _CatalogKey provider = GlobalKey();
      final CatalogNotifier first = CatalogNotifier([]);
      final CatalogNotifier second = CatalogNotifier([]);
      VoidCallback? reload;

      await tester.pumpWidget(
        host(
          SwappableProvider<CatalogNotifier>(
            key: provider,
            initialValue: first,
            child: AsyncStateBuilder(
              source: (context) => context.source<CatalogNotifier>(),
              dataBuilder: (_, items, _) => const SizedBox(),
              loadingBuilder: (_, _) => const SizedBox(),
              emptyBuilder: (_, onReload) {
                reload = onReload;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      await tester.pump();

      provider.currentState!.swap(second);
      await tester.pump();

      reload!();
      await tester.pump();

      expect(first.buildCount, 1);
      expect(second.buildCount, 2);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    testWidgets('retries the notifier it moved to from its error view', (
      tester,
    ) async {
      final _CatalogKey provider = GlobalKey();
      final CatalogNotifier first = CatalogNotifier(['Shoes'])
        ..failure = StateError('offline');
      final CatalogNotifier second = CatalogNotifier(['Hats'])
        ..failure = StateError('offline');
      final List<String> errors = [];
      VoidCallback? retry;

      await tester.pumpWidget(
        host(
          SwappableProvider<CatalogNotifier>(
            key: provider,
            initialValue: first,
            child: AsyncStateConsumer(
              source: (context) => context.source<CatalogNotifier>(),
              dataBuilder: (_, items, _) => Text(items.join()),
              loadingBuilder: (_, _) => const SizedBox(),
              errorBuilder: (_, details) {
                retry = details.onRetry;
                return const SizedBox();
              },
              onError: (_, details) => errors.add(details.message),
            ),
          ),
        ),
      );
      await tester.pump();

      provider.currentState!.swap(second);
      await tester.pump();

      // Both failed before the widget subscribed, and moving to the second
      // catalog's error isn't an error event either.
      expect(errors, isEmpty);
      expect(retry, isNotNull);

      second.failure = null;
      retry!();
      await tester.pump();
      await tester.pump();

      expect(first.buildCount, 1);
      expect(second.buildCount, 2);
      expect(find.text('Hats'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    testWidgets('follows a swap of the holder of an async notifier', (
      tester,
    ) async {
      final GlobalKey<SwappableProviderState<FeedOwner>> provider = GlobalKey();
      final FeedOwner first = FeedOwner('first');
      final FeedOwner second = FeedOwner('second');
      final List<String> built = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<FeedOwner>(
            key: provider,
            initialValue: first,
            child: AsyncStateBuilder(
              source: (context) => context.source<FeedOwner>().feed,
              dataBuilder: (_, data, _) {
                built.add(data);
                return Text(data);
              },
            ),
          ),
        ),
      );

      provider.currentState!.swap(second);
      await tester.pump();

      first.feed.emit(const AsyncData('first, stale'));
      second.feed.emit(const AsyncData('second, new'));
      await tester.pump();

      expect(built, ['first', 'second', 'second, new']);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });
  });
}
