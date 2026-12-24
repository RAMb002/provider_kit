# cubit_kit recipes

Patterns for common screens, built from the pieces in the [README](../README.md).

- [Pagination](#pagination)
- [Pagination in a Bloc](#pagination-in-a-bloc)
- [Optimistic updates](#optimistic-updates)
- [Loads that depend on each other](#loads-that-depend-on-each-other)

## Pagination

Load the first page in `build`, and the next ones with a mutation. The mutation gives the footer of the list its own loading and error state, so the list stays on screen:

```dart
typedef ProductPage = ({List<Product> items, bool hasMore});

class ProductsCubit extends FutureCubit<ProductPage> {
  ProductsCubit(this.repository);

  final ProductRepository repository;

  late final Mutation<void> nextPageMutation = mutation();

  @override
  Future<ProductPage> build() async {
    nextPageMutation.reset();
    final List<Product> items = await repository.fetchProducts(offset: 0);
    return (items: items, hasMore: items.isNotEmpty);
  }

  Future<void> loadNextPage() async {
    final ProductPage? page = state.dataOrNull;
    if (page == null || !page.hasMore || nextPageMutation.isLoading) return;

    await nextPageMutation.run(() async {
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

- `reset()` clears a failed or running page when the list loads again.
- `isLoading` ignores the extra calls that scrolling makes.
- The token drops a page that arrives after a reload.

The footer follows the mutation:

```dart
class NextPageFooter extends StatelessWidget {
  const NextPageFooter({super.key, required this.hasMore});

  final bool hasMore;

  @override
  Widget build(BuildContext context) {
    void loadNextPage() => context.read<ProductsCubit>().loadNextPage();

    return StateBuilder(
      source: (context) => context.source<ProductsCubit>().nextPageMutation,
      builder: (context, nextPage, child) => switch (nextPage) {
        MutationLoading() => const CircularProgressIndicator(),
        MutationError() => TextButton(
          onPressed: loadNextPage,
          child: const Text('Retry'),
        ),
        _ when hasMore => TextButton(
          onPressed: loadNextPage,
          child: const Text('Load more'),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}
```

## Pagination in a Bloc

The same pattern works in an event handler. The token comes from the task, and the handler emits the new page:

```dart
class ProductsBloc extends SourceBloc<ProductsEvent, ProductsState> {
  ProductsBloc(this.repository) : super(const ProductsState()) {
    on<ProductsRequested>((event, emit) => productsTask.refresh());
    on<NextPageRequested>(_loadNextPage);
  }

  final ProductRepository repository;

  late final Mutation<void> nextPageMutation = mutation();

  late final FutureTask<ProductPage> productsTask = futureTask(
    build: () async {
      nextPageMutation.reset();
      final List<Product> items = await repository.fetchProducts(offset: 0);
      return (items: items, hasMore: items.isNotEmpty);
    },
    loadEvent: const ProductsRequested(),
    select: (state) => state.products,
    update: (state, products) => state.copyWith(products: products),
  );

  Future<void> _loadNextPage(
    NextPageRequested event,
    Emitter<ProductsState> emit,
  ) async {
    final ProductPage? page = state.products.dataOrNull;
    if (page == null || !page.hasMore || nextPageMutation.isLoading) return;

    await nextPageMutation.run(() async {
      final AsyncTaskToken token = productsTask.token();
      final List<Product> next = await repository.fetchProducts(
        offset: page.items.length,
      );
      if (token.isOutdated) return;

      final ProductPage products = (
        items: [...page.items, ...next],
        hasMore: next.isNotEmpty,
      );
      emit(state.copyWith(products: AsyncData(products)));
    });
  }
}
```

## Optimistic updates

Show the change at once, run the request with a mutation, and restore the item if the request fails. Changing only that item keeps the other updates that were made in the meantime:

```dart
class ProductsCubit extends FutureCubit<List<Product>> {
  ProductsCubit(this.repository);

  final ProductRepository repository;

  late final MutationGroup<void> favoriteMutations = mutationGroup();

  @override
  Future<List<Product>> build() => repository.fetchProducts();

  Future<void> toggleFavorite(Product product) async {
    final bool isFavorite = !product.isFavorite;
    _setFavorite(product.id, isFavorite);

    await favoriteMutations(product.id).run(
      () => repository.setFavorite(product.id, isFavorite),
      onError: (error, stackTrace) => _setFavorite(product.id, !isFavorite),
    );
  }

  void _setFavorite(int id, bool isFavorite) {
    final List<Product>? products = state.dataOrNull;
    if (products == null) return;

    setData([
      for (final Product product in products)
        product.id == id ? product.copyWith(isFavorite: isFavorite) : product,
    ]);
  }
}
```

Disable the button while the mutation of its item runs, so that the requests of one item never overlap:

```dart
StateBuilder(
  source: (context) =>
      context.source<ProductsCubit>().favoriteMutations(product.id),
  builder: (context, state, child) => IconButton(
    onPressed: state.isLoading
        ? null
        : () => context.read<ProductsCubit>().toggleFavorite(product),
    icon: Icon(product.isFavorite ? Icons.favorite : Icons.favorite_border),
  ),
);
```

## Loads that depend on each other

When one request needs the result of another, await both in the same `build`. The screen then has one loading state, one error, and one retry:

```dart
class OrdersCubit extends FutureCubit<List<Order>> {
  OrdersCubit(this.repository);

  final ShopRepository repository;

  @override
  Future<List<Order>> build() async {
    final User user = await repository.fetchUser();
    return repository.fetchOrders(user.id);
  }
}
```

Requests that do not depend on each other can run together:

```dart
@override
Future<Dashboard> build() async {
  final (List<Movie> movies, Profile profile) = await (
    repository.fetchMovies(),
    repository.fetchProfile(),
  ).wait;

  return Dashboard(movies: movies, profile: profile);
}
```
