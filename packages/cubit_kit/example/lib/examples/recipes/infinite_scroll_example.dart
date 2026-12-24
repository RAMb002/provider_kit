import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/load_more_footer.dart';
import 'package:cubit_kit_example/widgets/product_list_view.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

typedef ProductPage = ({List<Product> items, bool hasMore});

/// Loads the first page in `build`, and the next ones with a mutation.
class ProductFeedCubit extends FutureCubit<ProductPage> {
  ProductFeedCubit(this.api);

  final ShopApi api;

  static const int pageSize = 20;

  late final Mutation<void> nextPageMutation = mutation();

  @override
  Future<ProductPage> build() async {
    // A page that failed or still loads belongs to the old list.
    nextPageMutation.reset();
    final List<Product> items = await api.fetchProducts(limit: pageSize);
    return (items: items, hasMore: items.length == pageSize);
  }

  Future<void> loadNextPage() async {
    final ProductPage? page = state.dataOrNull;
    if (page == null || !page.hasMore || nextPageMutation.isLoading) return;

    await nextPageMutation.run(() async {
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

/// Pagination: the first page is the state of the Cubit, and the footer
/// follows the mutation that loads the next one.
class InfiniteScrollExample extends StatelessWidget {
  const InfiniteScrollExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProductFeedCubit(context.read<ShopApi>()),
      child: AsyncStateBuilder(
        source: (context) => context.source<ProductFeedCubit>(),
        dataBuilder: (context, page, child) {
          final ProductFeedCubit feed = context.source<ProductFeedCubit>();

          return ProductListView(
            page.items,
            onRefresh: feed.refresh,
            onEndReached: () {
              // After a failure, only the retry button loads again.
              if (!feed.nextPageMutation.isError) feed.loadNextPage();
            },
            footer: StateBuilder(
              source: (context) => feed.nextPageMutation,
              builder: (context, nextPage, child) => LoadMoreFooter(
                isLoading: nextPage.isLoading,
                hasFailed: nextPage.isError,
                hasMore: page.hasMore,
                onRetry: feed.loadNextPage,
              ),
            ),
          );
        },
      ),
    );
  }
}
