import 'package:cubit_kit_example/data/network_cubit.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/examples/recipes/infinite_scroll_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  configureForTests();

  Future<void> scrollToEnd(WidgetTester tester) async {
    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pump();
  }

  group('Infinite scroll', () {
    testWidgets('loads every page, and retries a failed one', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Infinite scroll');
      await finishRequest(tester);

      await simulate(tester, 'Fail next request');
      await scrollToEnd(tester);
      await finishRequest(tester);
      expect(find.text("Couldn't load more. Retry"), findsOneWidget);

      // Scrolling on doesn't load the failed page again.
      await scrollToEnd(tester);
      await finishRequest(tester);
      expect(find.text("Couldn't load more. Retry"), findsOneWidget);

      await tester.tap(find.text("Couldn't load more. Retry"));
      await finishRequest(tester);
      await scrollToEnd(tester);
      await finishRequest(tester);
      await scrollToEnd(tester);

      expect(find.text("You've seen everything"), findsOneWidget);
    });

    testWidgets('lets scrolling load again after a refresh clears a failed '
        'page', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Infinite scroll');
      await finishRequest(tester);

      await simulate(tester, 'Fail next request');
      await scrollToEnd(tester);
      await finishRequest(tester);
      expect(find.text("Couldn't load more. Retry"), findsOneWidget);

      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show();
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load more. Retry"), findsNothing);

      // The second page, then the third and last one.
      await scrollToEnd(tester);
      await finishRequest(tester);
      await scrollToEnd(tester);
      await finishRequest(tester);
      await scrollToEnd(tester);
      expect(find.text("You've seen everything"), findsOneWidget);
    });

    testWidgets('drops a page that was requested during a refresh', (
      tester,
    ) async {
      final NetworkCubit network = NetworkCubit();
      final ProductFeedCubit feed = ProductFeedCubit(ShopApi(network));
      await finishRequest(tester);

      feed.refresh();
      await tester.pump(const Duration(milliseconds: 300));
      feed.loadNextPage();
      await finishRequest(tester);
      expect(feed.state.data.items, hasLength(ProductFeedCubit.pageSize));

      feed.loadNextPage();
      await finishRequest(tester);
      expect(feed.state.data.items, hasLength(ProductFeedCubit.pageSize * 2));

      await feed.close();
      await network.close();
    });

    testWidgets('keeps a page that arrives after a failed refresh', (
      tester,
    ) async {
      final NetworkCubit network = NetworkCubit();
      final ProductFeedCubit feed = ProductFeedCubit(ShopApi(network));
      await finishRequest(tester);

      network.toggle(NetworkCondition.slowNetwork);
      feed.loadNextPage();
      await tester.pump();

      network
        ..toggle(NetworkCondition.slowNetwork)
        ..toggle(NetworkCondition.failNextRequest);
      feed.refresh();
      await finishRequest(tester);
      expect(feed.state.data.items, hasLength(ProductFeedCubit.pageSize));

      await tester.pump(const Duration(seconds: 3));
      expect(feed.state.data.items, hasLength(ProductFeedCubit.pageSize * 2));

      await feed.close();
      await network.close();
    });

    testWidgets('drops a page that arrives after a refresh', (tester) async {
      final NetworkCubit network = NetworkCubit();
      final ProductFeedCubit feed = ProductFeedCubit(ShopApi(network));
      await finishRequest(tester);
      expect(feed.state.data.items, hasLength(ProductFeedCubit.pageSize));

      network.toggle(NetworkCondition.slowNetwork);
      feed.loadNextPage();
      await tester.pump();
      expect(feed.nextPageMutation.isLoading, isTrue);

      network.toggle(NetworkCondition.slowNetwork);
      feed.refresh();
      await finishRequest(tester);
      expect(feed.nextPageMutation.isLoading, isFalse);

      // The slow page arrives now.
      await tester.pump(const Duration(seconds: 3));
      expect(feed.state.data.items, hasLength(ProductFeedCubit.pageSize));

      await feed.close();
      await network.close();
    });
  });

  group('The wishlist', () {
    testWidgets('shows a favorite at once, and undoes it on failure', (
      tester,
    ) async {
      await startApp(tester);
      await openExample(tester, 'Wishlist');
      await finishRequest(tester);

      await tester.tap(find.byTooltip('Add Studio Headphones to favorites'));
      await tester.pumpAndSettle(const Duration(milliseconds: 10));
      expect(
        find.byTooltip('Remove Studio Headphones from favorites'),
        findsOneWidget,
      );
      await finishRequest(tester);
      expect(
        find.byTooltip('Remove Studio Headphones from favorites'),
        findsOneWidget,
      );

      await simulate(tester, 'Fail next request');
      await tester.tap(find.byTooltip('Add Linen Throw to favorites'));
      await tester.pump();
      await tester.pump();
      expect(
        find.byTooltip('Remove Linen Throw from favorites'),
        findsOneWidget,
      );

      await finishRequest(tester);
      expect(find.byTooltip('Add Linen Throw to favorites'), findsOneWidget);
      expect(
        find.text("Couldn't save your favorite. It was undone."),
        findsOneWidget,
      );
    });

    testWidgets('undoes only the favorite that failed', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Wishlist');
      await finishRequest(tester);
      await simulate(tester, 'Fail next request');

      await tester.tap(find.byTooltip('Add Studio Headphones to favorites'));
      await tester.pump();
      await tester.tap(find.byTooltip('Add Linen Throw to favorites'));
      await finishRequest(tester);

      expect(
        find.byTooltip('Add Studio Headphones to favorites'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Remove Linen Throw from favorites'),
        findsOneWidget,
      );
    });
  });
}
