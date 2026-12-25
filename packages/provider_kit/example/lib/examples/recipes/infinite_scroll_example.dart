import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/load_more_footer.dart';
import 'package:provider_kit_example/widgets/product_list_view.dart';

typedef ProductPage = ({List<Product> items, bool hasMore});

/// Loads the first page in `build`, and the next ones with a mutation.
class ProductFeedNotifier extends FutureNotifier<ProductPage> {
  ProductFeedNotifier(this.api);

  final ShopApi api;

  static const int pageSize = 20;

  /// Tracks loading the next page.
  late final Mutation<void> loadMoreMutation = mutation();

  @override
  Future<ProductPage> build() async {
    // A page that failed or still loads belongs to the old list.
    loadMoreMutation.reset();
    final List<Product> items = await api.fetchProducts(limit: pageSize);
    return (items: items, hasMore: items.length == pageSize);
  }

  /// Loads the next page, unless the last attempt failed.
  Future<void> loadMore() async {
    if (loadMoreMutation.isError) return;
    await retryLoadMore();
  }

  /// Loads the next page.
  Future<void> retryLoadMore() async {
    final ProductPage? page = dataOrNull;
    if (page == null || !page.hasMore || loadMoreMutation.isLoading) return;

    await loadMoreMutation.run(() async {
      final List<Product> next = await api.fetchProducts(
        offset: page.items.length,
        limit: pageSize,
      );
      // The list changed while this page loaded: drop the page.
      if (dataOrNull != page) return;

      setData((
        items: [...page.items, ...next],
        hasMore: next.length == pageSize,
      ));
    });
  }
}

/// Pagination: the first page is the notifier's state, and the footer
/// follows the mutation that loads the next one.
class InfiniteScrollExample extends StatelessWidget {
  const InfiniteScrollExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ProductFeedNotifier(context.read<ShopApi>()),
      child: AsyncStateBuilder(
        source: (context) => context.source<ProductFeedNotifier>(),
        dataBuilder: (context, page, child) {
          final ProductFeedNotifier feed = context
              .source<ProductFeedNotifier>();

          return ProductListView(
            page.items,
            onRefresh: feed.refresh,
            onEndReached: feed.loadMore,
            footer: StateBuilder(
              source: (context) =>
                  context.source<ProductFeedNotifier>().loadMoreMutation,
              builder: (context, loadMore, child) => LoadMoreFooter(
                isLoading: loadMore.isLoading,
                hasFailed: loadMore.isError,
                hasMore: page.hasMore,
                onRetry: feed.retryLoadMore,
              ),
            ),
          );
        },
      ),
    );
  }
}
