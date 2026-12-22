# change_notifier_kit recipes

Patterns for common screens, built from the pieces in the [README](../README.md).

- [Pagination](#pagination)
- [Optimistic updates](#optimistic-updates)

## Pagination

Load the first page in `build`, and the next ones with a mutation. The mutation gives the "load more" footer its own loading and error state, so the list stays on screen, and `ignoreIfBusy` drops the extra calls that scrolling makes. The token drops a page that arrives after a refresh:

```dart
typedef ProductPage = ({List<Product> items, bool hasMore});

class ProductsNotifier extends FutureNotifier<ProductPage>
    with NotifierResourcesMixin {
  ProductsNotifier(this.repository);

  final ProductRepository repository;

  late final Mutation<void> loadMoreMutation = mutation(
    concurrency: MutationConcurrency.ignoreIfBusy,
  );

  @override
  Future<ProductPage> build() async {
    final List<Product> items = await repository.fetchProducts(offset: 0);
    return (items: items, hasMore: items.isNotEmpty);
  }

  Future<void> loadMore() async {
    final ProductPage? page = dataOrNull;
    if (page == null || !page.hasMore) return;

    await loadMoreMutation.run(() async {
      final AsyncTaskToken token = this.token();
      final List<Product> next = await repository.fetchProducts(
        offset: page.items.length,
      );
      if (token.isOutdated) return;

      setData((items: [...page.items, ...next], hasMore: next.isNotEmpty));
    });
  }
}
```

The footer follows the mutation:

```dart
AsyncStateBuilder(
  source: (context) => productsNotifier,
  dataBuilder: (context, page, child) => ProductList(
    page.items,
    footer: StateBuilder(
      source: (context) => productsNotifier.loadMoreMutation,
      builder: (context, loadMore, child) => switch (loadMore) {
        MutationLoading() => const CircularProgressIndicator(),
        MutationError() => TextButton(
          onPressed: productsNotifier.loadMore,
          child: const Text('Retry'),
        ),
        _ when page.hasMore => TextButton(
          onPressed: productsNotifier.loadMore,
          child: const Text('Load more'),
        ),
        _ => const SizedBox.shrink(),
      },
    ),
  ),
);
```

## Optimistic updates

Show the change at once, run the request with a mutation, and roll back if it fails. Roll back only when the state is still the one you set, so a newer state, such as a refresh, isn't overwritten:

```dart
class ProductsNotifier extends FutureNotifier<List<Product>>
    with NotifierResourcesMixin {
  ProductsNotifier(this.repository);

  final ProductRepository repository;

  late final Mutation<void> favoriteMutation = mutation();

  @override
  Future<List<Product>> build() => repository.fetchProducts();

  Future<void> toggleFavorite(Product product) async {
    final List<Product> previous = data;
    final List<Product> optimistic = [
      for (final Product item in previous)
        item.id == product.id
            ? item.copyWith(isFavorite: !item.isFavorite)
            : item,
    ];
    setData(optimistic);

    await favoriteMutation.run(
      () => repository.setFavorite(product.id, !product.isFavorite),
      onError: (error, stackTrace) {
        if (identical(dataOrNull, optimistic)) setData(previous);
      },
    );
  }
}
```

Show the failure with a listener on the mutation:

```dart
StateListener(
  source: (context) => productsNotifier.favoriteMutation,
  listener: (context, state) {
    if (state is MutationError) showMessage(context, 'Could not save');
  },
  child: const ProductsPage(),
);
```

When several updates can overlap, such as toggling several products quickly, roll back only the product that failed instead of the whole list.
