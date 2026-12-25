import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/category_chips.dart';
import 'package:provider_kit_example/widgets/product_list_view.dart';

typedef CategoryBrowserState = ({
  Category? category,
  AsyncState<List<Product>> products,
});

/// One state with the selected category, which exists even while loading,
/// and the products of that category, loaded by a task.
class CategoryBrowserNotifier extends StateNotifier<CategoryBrowserState> {
  CategoryBrowserNotifier(this.api)
    : super((category: null, products: const AsyncLoading())) {
    _products.startBuild();
  }

  final ShopApi api;

  late final FutureTask<List<Product>> _products = futureTask(
    build: () => api.fetchProducts(category: state.category),
    getState: () => state.products,
    setState: (products) =>
        state = (category: state.category, products: products),
  );

  void selectCategory(Category? category) {
    state = (category: category, products: state.products);
    _products.rebuild();
  }

  /// Lets views reload the products, without publishing or disposing.
  AsyncOperations get productsTask => _products;
}

/// `StateNotifier` with `futureTask`: the chips stay usable while the
/// products of the selected category load.
class CategoryBrowserExample extends StatelessWidget {
  const CategoryBrowserExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CategoryBrowserNotifier(context.read<ShopApi>()),
      child: Column(
        children: [
          StateBuilder.select(
            source: (context) => context.source<CategoryBrowserNotifier>(),
            selector: (state) => state.category,
            builder: (context, category, child) => CategoryChips(
              selected: category,
              onSelected: (category) => context
                  .read<CategoryBrowserNotifier>()
                  .selectCategory(category),
            ),
          ),
          Expanded(
            child: StateBuilder.select(
              source: (context) => context.source<CategoryBrowserNotifier>(),
              selector: (state) => state.products,
              builder: (context, products, child) {
                final AsyncOperations productsTask = context
                    .source<CategoryBrowserNotifier>()
                    .productsTask;

                return AsyncStateView(
                  state: products,
                  operations: productsTask,
                  dataBuilder: (context, products, child) => ProductListView(
                    products,
                    onRefresh: productsTask.refresh,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
