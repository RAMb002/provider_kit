import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/load_more_footer.dart';
import 'package:change_notifier_kit_example/widgets/product_list_view.dart';
import 'package:material_ui/material_ui.dart';

typedef ProductPage = ({List<Product> items, bool hasMore});

/// Loads the first page in `build`, and the next ones with a mutation.
class ProductFeedNotifier extends FutureNotifier<ProductPage>
    with NotifierResourcesMixin {
  ProductFeedNotifier(this.api);

  final ShopApi api;

  static const int pageSize = 20;

  /// Tracks loading the next page. Extra calls while one loads are ignored.
  late final Mutation<void> loadMoreMutation = mutation(
    concurrency: MutationConcurrency.ignoreIfBusy,
  );

  @override
  Future<ProductPage> build() async {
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
    if (page == null || !page.hasMore) return;

    await loadMoreMutation.run(() async {
      final AsyncTaskToken token = this.token();
      final List<Product> next = await api.fetchProducts(
        offset: page.items.length,
        limit: pageSize,
      );
      // A refresh made this page outdated: drop it.
      if (token.isOutdated) return;

      setData((
        items: [...page.items, ...next],
        hasMore: next.length == pageSize,
      ));
    });
  }
}

/// Pagination: the first page is the notifier's state, and the footer
/// follows the mutation that loads the next one.
class InfiniteScrollExample extends StatefulWidget {
  const InfiniteScrollExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<InfiniteScrollExample> createState() => _InfiniteScrollExampleState();
}

class _InfiniteScrollExampleState extends State<InfiniteScrollExample>
    with StateResourcesMixin<InfiniteScrollExample> {
  late final ProductFeedNotifier feed = ProductFeedNotifier(widget.api)
      .disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return AsyncStateBuilder(
      source: (context) => feed,
      dataBuilder: (context, page, child) => ProductListView(
        page.items,
        onRefresh: feed.refresh,
        onEndReached: feed.loadMore,
        footer: StateBuilder(
          source: (context) => feed.loadMoreMutation,
          builder: (context, loadMore, child) => LoadMoreFooter(
            isLoading: loadMore.isLoading,
            hasFailed: loadMore.isError,
            hasMore: page.hasMore,
            onRetry: feed.retryLoadMore,
          ),
        ),
      ),
    );
  }
}
